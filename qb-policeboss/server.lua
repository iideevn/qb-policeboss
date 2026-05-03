

local QBCore = exports['qb-core']:GetCoreObject()

local MIN_GRADE = Config.MinGrade or 0
local MAX_GRADE = Config.MaxGrade or 12

local function GetTargetPlayer(id)
    id = tonumber(id)
    if not id then return nil end
    return QBCore.Functions.GetPlayer(id)
end

local function GetJobGradeLevel(job)
    if not job then return 0 end
    local g = job.grade
    if type(g) == "table" then
        return g.level or g.grade or 0
    end
    return tonumber(g) or 0
end

local function IsBoss(src)
    local xPlayer = QBCore.Functions.GetPlayer(src)
    if not xPlayer then return false end

    local job = xPlayer.PlayerData.job
    if not job or job.name ~= Config.JobName then return false end

    local grade = GetJobGradeLevel(job)
    return grade >= (Config.MinBossGrade or 0)
end

local function EnsureBudgetRow()
    MySQL.insert.await(
        "INSERT IGNORE INTO job_budgets (job_key, amount) VALUES (?, ?)",
        { Config.BudgetKey, 0 }
    )
end

local function GetBudget()
    EnsureBudgetRow()
    local amount = MySQL.scalar.await(
        "SELECT amount FROM job_budgets WHERE job_key = ?",
        { Config.BudgetKey }
    )
    return amount or 0
end

local function AddBudget(amount)
    amount = tonumber(amount) or 0
    if amount <= 0 then return end
    EnsureBudgetRow()
    MySQL.update.await(
        "UPDATE job_budgets SET amount = amount + ? WHERE job_key = ?",
        { amount, Config.BudgetKey }
    )
end

local function RemoveBudget(amount)
    amount = tonumber(amount) or 0
    if amount <= 0 then return end
    EnsureBudgetRow()
    MySQL.update.await(
        "UPDATE job_budgets SET amount = amount - ? WHERE job_key = ? AND amount >= ?",
        { amount, Config.BudgetKey, amount }
    )
end

local function SendNotify(targetSrc, title, message, ntype, time)
    TriggerClientEvent("qb_policeboss:client:Notify", targetSrc, {
        title   = title or "Notification",
        message = message or "",
        type    = ntype or "info",
        time    = time or 4500
    })
end

local function LogAttendance(citizenid, name, action, meta)
    local ok, err = pcall(function()
        MySQL.insert.await(
            "INSERT INTO police_attendance (citizenid, name, action, meta) VALUES (?, ?, ?, ?)",
            { citizenid or "N/A", name or "", action or "note", json.encode(meta or {}) }
        )
    end)
    if not ok then
        print(("^1[qb-policeboss] Failed to insert police_attendance: %s^7"):format(err or "unknown"))
    end
end

CreateThread(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS job_budgets (
            id INT AUTO_INCREMENT PRIMARY KEY,
            job_key VARCHAR(60) UNIQUE,
            amount BIGINT NOT NULL DEFAULT 0
        )
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS police_attendance (
            id INT AUTO_INCREMENT PRIMARY KEY,
            citizenid VARCHAR(50) NOT NULL,
            name VARCHAR(120) NOT NULL,
            action VARCHAR(32) NOT NULL,
            meta JSON NULL,
            occurred_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )
    ]])
end)

local function ClampGrade(g)
    g = tonumber(g) or 0
    if g < MIN_GRADE then return MIN_GRADE end
    if g > MAX_GRADE then return MAX_GRADE end
    return g
end

local function RankLabel(jobName, grade)
    local job = QBCore.Shared.Jobs and QBCore.Shared.Jobs[jobName or Config.JobName]
    if job and job.grades then
        local g = job.grades[tostring(grade)]
        if g then return g.label or g.name or ("Grade " .. tostring(grade)) end
    end
    return "Grade " .. tostring(grade)
end

QBCore.Functions.CreateCallback("qb_policeboss:GetAllData", function(source, cb)
    if not IsBoss(source) then
        cb({ employees = {}, budget = 0 })
        return
    end

    local jobName  = Config.JobName
    local employees = {}

    local result = MySQL.query.await("SELECT citizenid, charinfo, job FROM players", {})
    if result and #result > 0 then
        for _, row in ipairs(result) do
            local jobData

            if row.job and row.job ~= "" then
                local ok, decoded = pcall(json.decode, row.job)
                if ok then jobData = decoded end
            end

            if jobData and jobData.name == jobName then
                local charinfo = {}
                if row.charinfo and row.charinfo ~= "" then
                    local ok2, decoded2 = pcall(json.decode, row.charinfo)
                    if ok2 then charinfo = decoded2 end
                end

                local firstname = charinfo.firstname or "Unknown"
                local lastname  = charinfo.lastname  or ""

                local gradeLevel = 0
                local gradeLabel = "Grade"

                if type(jobData.grade) == "table" then
                    gradeLevel = jobData.grade.level or jobData.grade.grade or 0
                    gradeLabel = jobData.grade.name or jobData.grade.label or ("Grade " .. gradeLevel)
                else
                    gradeLevel = jobData.grade or 0
                    gradeLabel = "Grade " .. gradeLevel
                end

                local onlineSrc = nil
                local onduty    = jobData.onduty or false

                for _, srcId in pairs(QBCore.Functions.GetPlayers()) do
                    local xP = QBCore.Functions.GetPlayer(srcId)
                    if xP and xP.PlayerData.citizenid == row.citizenid then
                        onlineSrc = srcId
                        onduty    = xP.PlayerData.job.onduty or false
                        break
                    end
                end

                employees[#employees+1] = {
                    citizenid   = row.citizenid,
                    name        = firstname .. " " .. lastname,
                    grade_level = gradeLevel,
                    grade_label = gradeLabel,
                    onduty      = onduty,
                    source      = onlineSrc,
                }
            end
        end
    end

    cb({
        employees = employees,
        budget    = GetBudget(),
    })
end)

RegisterNetEvent("qb_policeboss:Hire", function(id, grade)
    local src = source
    if not IsBoss(src) then return end

    grade = ClampGrade(grade)
    local target = GetTargetPlayer(id)
    if not target then return end

    target.Functions.SetJob(Config.JobName, grade)

    local boss = QBCore.Functions.GetPlayer(src)
    local bName = boss and boss.PlayerData.charinfo
        and (boss.PlayerData.charinfo.firstname .. " " .. boss.PlayerData.charinfo.lastname)
        or GetPlayerName(src)
    local tName = target.PlayerData.charinfo
        and (target.PlayerData.charinfo.firstname .. " " .. target.PlayerData.charinfo.lastname)
        or GetPlayerName(target.PlayerData.source)

    SendNotify(src, "Notification", ("تم توظيف %s على رتبة %s"):format(tName, RankLabel(Config.JobName, grade)), "success")
    SendNotify(target.PlayerData.source, "Notification", "تم توظيفك في الشرطة", "success")

    LogAttendance(target.PlayerData.citizenid, tName, "hire", { by = bName, grade = grade })
end)

RegisterNetEvent("qb_policeboss:SetGrade", function(id, grade)
    local src = source
    if not IsBoss(src) then return end

    grade = ClampGrade(grade)
    local target = GetTargetPlayer(id)
    if not target then return end

    target.Functions.SetJob(Config.JobName, grade)

    local boss = QBCore.Functions.GetPlayer(src)
    local bName = boss and boss.PlayerData.charinfo
        and (boss.PlayerData.charinfo.firstname .. " " .. boss.PlayerData.charinfo.lastname)
        or GetPlayerName(src)
    local tName = target.PlayerData.charinfo
        and (target.PlayerData.charinfo.firstname .. " " .. target.PlayerData.charinfo.lastname)
        or GetPlayerName(target.PlayerData.source)
    local label = RankLabel(Config.JobName, grade)

    SendNotify(src, "Notification", ("تم تعيين رتبة %s إلى %s"):format(tName, label), "success")
    SendNotify(target.PlayerData.source, "Notification", ("تم تغيير رتبتك إلى %s"):format(label), "info")
    LogAttendance(target.PlayerData.citizenid, tName, "setgrade", { by = bName, grade = grade })
end)

local function ChangeGrade(id, step)
    local src = source
    if not IsBoss(src) then return end

    step = tonumber(step) or 1

    local target = GetTargetPlayer(id)
    if not target then return end

    local job = target.PlayerData.job
    if job.name ~= Config.JobName then return end

    local current  = GetJobGradeLevel(job)
    local newGrade = ClampGrade(current + step)

    if newGrade == current then
        if step > 0 then
            SendNotify(
                src,
                "Notification",
                ("وصل %s لأعلى رتبة (%d)"):format(GetPlayerName(target.PlayerData.source), MAX_GRADE),
                "error"
            )
        else
            SendNotify(
                src,
                "Notification",
                ("وصل %s لأدنى رتبة (%d)"):format(GetPlayerName(target.PlayerData.source), MIN_GRADE),
                "error"
            )
        end
        return
    end

    target.Functions.SetJob(Config.JobName, newGrade)

    local boss = QBCore.Functions.GetPlayer(src)
    local bName = boss and boss.PlayerData.charinfo
        and (boss.PlayerData.charinfo.firstname .. " " .. boss.PlayerData.charinfo.lastname)
        or GetPlayerName(src)
    local tName = target.PlayerData.charinfo
        and (target.PlayerData.charinfo.firstname .. " " .. target.PlayerData.charinfo.lastname)
        or GetPlayerName(target.PlayerData.source)
    local label = RankLabel(Config.JobName, newGrade)

    local act = step > 0 and "promote" or "demote"
    if step > 0 then
        SendNotify(src, "Notification", ("تمت ترقية %s إلى %s"):format(tName, label), "success")
        SendNotify(target.PlayerData.source, "Notification", ("تمت ترقيتك إلى %s"):format(label), "success")
    else
        SendNotify(src, "Notification", ("تم تنزيل %s إلى %s"):format(tName, label), "warn")
        SendNotify(target.PlayerData.source, "Notification", ("تم تنزيلك إلى %s"):format(label), "warn")
    end
    LogAttendance(target.PlayerData.citizenid, tName, act, { by = bName, grade = newGrade })
end

RegisterNetEvent("qb_policeboss:Promote", function(id)
    ChangeGrade(id, 1)
end)

RegisterNetEvent("qb_policeboss:Demote", function(id)
    ChangeGrade(id, -1)
end)

RegisterNetEvent("qb_policeboss:SetDuty", function(id, duty)
    local src = source
    if not IsBoss(src) then return end

    local target = GetTargetPlayer(id)
    if not target then return end

    duty = (duty == true or duty == 1 or duty == "true")
    target.Functions.SetJobDuty(duty)

    local boss = QBCore.Functions.GetPlayer(src)
    local bName = boss and boss.PlayerData.charinfo
        and (boss.PlayerData.charinfo.firstname .. " " .. boss.PlayerData.charinfo.lastname)
        or GetPlayerName(src)
    local tName = target.PlayerData.charinfo
        and (target.PlayerData.charinfo.firstname .. " " .. target.PlayerData.charinfo.lastname)
        or GetPlayerName(target.PlayerData.source)

    SendNotify(
        src,
        "Notification",
        ("تم %s %s %s الخدمة"):format(duty and "إدخال" or "إخراج", tName, duty and "إلى" or "من"),
        "info"
    )
    SendNotify(target.PlayerData.source, "Notification", duty and "دخلت الخدمة" or "خرجت من الخدمة", "info")
    LogAttendance(
        target.PlayerData.citizenid,
        tName,
        duty and "duty_on" or "duty_off",
        { by = bName }
    )
end)

RegisterNetEvent("qb_policeboss:Fire", function(id)
    local src = source
    if not IsBoss(src) then return end

    local target = GetTargetPlayer(id)
    if not target then return end

    target.Functions.SetJob("unemployed", 0)

    local boss = QBCore.Functions.GetPlayer(src)
    local bName = boss and boss.PlayerData.charinfo
        and (boss.PlayerData.charinfo.firstname .. " " .. boss.PlayerData.charinfo.lastname)
        or GetPlayerName(src)
    local tName = target.PlayerData.charinfo
        and (target.PlayerData.charinfo.firstname .. " " .. target.PlayerData.charinfo.lastname)
        or GetPlayerName(target.PlayerData.source)

    SendNotify(src, "Notification", ("تم فصل %s"):format(tName), "error")
    SendNotify(target.PlayerData.source, "Notification", "تم فصلك من الشرطة", "error")
    LogAttendance(target.PlayerData.citizenid, tName, "fire", { by = bName })
end)

RegisterNetEvent("qb_policeboss:Deposit", function(amount)
    local src = source
    if not IsBoss(src) then return end
    local boss = QBCore.Functions.GetPlayer(src)
    if not boss then return end

    amount = tonumber(amount) or 0
    if amount <= 0 then return end

    if boss.Functions.RemoveMoney("cash", amount) then
        AddBudget(amount)
        SendNotify(src, "Notification", ("تم إيداع $%d في ميزانية القسم"):format(amount), "success")
    end
end)

RegisterNetEvent("qb_policeboss:Withdraw", function(amount)
    local src = source
    if not IsBoss(src) then return end
    local boss = QBCore.Functions.GetPlayer(src)
    if not boss then return end

    amount = tonumber(amount) or 0
    if amount <= 0 then return end

    local current = GetBudget()
    if current < amount then
        SendNotify(src, "Notification", "لا توجد ميزانية كافية", "error")
        return
    end

    RemoveBudget(amount)
    boss.Functions.AddMoney("cash", amount)
    SendNotify(src, "Notification", ("تم سحب $%d من ميزانية القسم"):format(amount), "success")
end)

RegisterNetEvent("qb_policeboss:Pay", function(id, amount)
    local src = source
    if not IsBoss(src) then return end
    local boss = QBCore.Functions.GetPlayer(src)
    if not boss then return end

    amount = tonumber(amount) or 0
    if amount <= 0 then return end

    local current = GetBudget()
    if current < amount then
        SendNotify(src, "Notification", "لا توجد ميزانية كافية", "error")
        return
    end

    local target = GetTargetPlayer(id)
    if not target then return end

    RemoveBudget(amount)
    target.Functions.AddMoney("cash", amount)

    local bName = boss.PlayerData.charinfo
        and (boss.PlayerData.charinfo.firstname .. " " .. boss.PlayerData.charinfo.lastname)
        or GetPlayerName(src)
    local tName = target.PlayerData.charinfo
        and (target.PlayerData.charinfo.firstname .. " " .. target.PlayerData.charinfo.lastname)
        or GetPlayerName(target.PlayerData.source)

    SendNotify(src, "Notification", ("تم دفع $%d إلى %s"):format(amount, tName), "success")
    SendNotify(target.PlayerData.source, "Notification", ("تم استلام $%d من القسم"):format(amount), "success")

    LogAttendance(target.PlayerData.citizenid, tName, "pay", { by = bName, amount = amount })
end)

RegisterNetEvent("qb_policeboss:NotifyPlayer", function(id, message)
    local src = source
    if not IsBoss(src) then return end

    local target = GetTargetPlayer(id)
    if not target then
        SendNotify(src, "Notification", "Target player offline", "error")
        return
    end

    if target.PlayerData.job.name ~= Config.JobName then
        SendNotify(src, "Notification", "الشخص ليس عسكري.", "error")
        return
    end

    local boss = QBCore.Functions.GetPlayer(src)
    local bName = boss and boss.PlayerData.charinfo
        and (boss.PlayerData.charinfo.firstname .. " " .. boss.PlayerData.charinfo.lastname)
        or GetPlayerName(src)
    local tName = target.PlayerData.charinfo
        and (target.PlayerData.charinfo.firstname .. " " .. target.PlayerData.charinfo.lastname)
        or GetPlayerName(target.PlayerData.source)

    SendNotify(target.PlayerData.source, "Notification", message or "Message", "info")
    SendNotify(src, "Notification", ("Sent to %s: %s"):format(tName, message or ""), "success")

    LogAttendance(target.PlayerData.citizenid, tName, "note", { by = bName, message = message })
end)

RegisterNetEvent("qb_policeboss:Attendance:Login", function()
    local src = source
    local xPlayer = QBCore.Functions.GetPlayer(src)
    if not xPlayer then return end

    if xPlayer.PlayerData.job.name ~= Config.JobName then
        SendNotify(src, "Notification", "Police only", "error")
        return
    end

    xPlayer.Functions.SetJobDuty(true)
    local char = xPlayer.PlayerData.charinfo
    local name = char and (char.firstname .. " " .. char.lastname) or GetPlayerName(src)
    SendNotify(src, "Notification", "You are now on duty", "success")
    LogAttendance(xPlayer.PlayerData.citizenid, name, "login", {})
end)

RegisterNetEvent("qb_policeboss:Attendance:Logout", function()
    local src = source
    local xPlayer = QBCore.Functions.GetPlayer(src)
    if not xPlayer then return end

    if xPlayer.PlayerData.job.name ~= Config.JobName then
        SendNotify(src, "Notification", "Police only", "error")
        return
    end

    xPlayer.Functions.SetJobDuty(false)
    local char = xPlayer.PlayerData.charinfo
    local name = char and (char.firstname .. " " .. char.lastname) or GetPlayerName(src)
    SendNotify(src, "Notification", "You are now off duty", "info")
    LogAttendance(xPlayer.PlayerData.citizenid, name, "logout", {})
end)
