local QBCore = exports['qb-core']:GetCoreObject()

local uiOpen = false

local function GetPlayerData()
    return QBCore.Functions.GetPlayerData()
end

local function GetPlayerJob()
    local data = GetPlayerData()
    return data and data.job or nil
end

local function GetJobGradeLevel(job)
    if not job then return 0 end
    local g = job.grade
    if type(g) == "table" then
        return g.level or g.grade or 0
    end
    return tonumber(g) or 0
end

local function CanOpenBoss()
    local job = GetPlayerJob()
    if not job then return false end
    if job.name ~= Config.JobName then
        return false
    end
    local lvl = GetJobGradeLevel(job)
    return lvl >= (Config.MinBossGrade or 0)
end

local function Notification(dataOrText, ntype, time)
    local payload
    if type(dataOrText) == "table" then
        payload = dataOrText
    else
        payload = { title = "Notification", message = tostring(dataOrText), type = ntype or "info", time = time or 4500 }
    end
    SendNUIMessage({ action = "notify", payload = payload })
end
exports("notification", Notification)

local function CloseBossUI()
    if not uiOpen then return end
    uiOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = "hide" })
end

local function OpenBossUI()
    if not CanOpenBoss() then
        Notification("You are not allowed to open boss menu", "error")
        return
    end

    Notification("Opening boss menu...", "info", 2000)

    QBCore.Functions.TriggerCallback("qb_policeboss:GetAllData", function(data)
        if not data then
            Notification("No data received from server", "error")
            return
        end

        uiOpen = true
        SetNuiFocus(true, true)

        SendNUIMessage({
            action    = "open",
            budget    = data.budget or 0,
            employees = data.employees or {},
            ranks     = Config.RankOptions or {}
        })
    end)
end

RegisterNUICallback("boss_close", function(_, cb)
    CloseBossUI()
    cb("ok")
end)

RegisterNUICallback("boss_refresh", function(_, cb)
    if not CanOpenBoss() then
        CloseBossUI()
        cb("noPerm")
        return
    end

    QBCore.Functions.TriggerCallback("qb_policeboss:GetAllData", function(data)
        if not data then
            cb("err")
            return
        end

        SendNUIMessage({
            action    = "refresh",
            budget    = data.budget or 0,
            employees = data.employees or {}
        })

        cb("ok")
    end)
end)

RegisterNUICallback("boss_deposit", function(data, cb)
    local amount = tonumber(data and data.amount or 0) or 0
    if amount <= 0 then cb("invalid") return end
    TriggerServerEvent("qb_policeboss:Deposit", amount)
    cb("ok")
end)

RegisterNUICallback("boss_withdraw", function(data, cb)
    local amount = tonumber(data and data.amount or 0) or 0
    if amount <= 0 then cb("invalid") return end
    TriggerServerEvent("qb_policeboss:Withdraw", amount)
    cb("ok")
end)

RegisterNUICallback("boss_hireById", function(data, cb)
    local id    = tonumber(data and data.id or 0) or 0
    local grade = tonumber(data and data.grade or 0) or 0
    if id <= 0 then cb("invalid") return end
    TriggerServerEvent("qb_policeboss:Hire", id, grade)
    cb("ok")
end)

RegisterNUICallback("boss_setGrade", function(data, cb)
    local id    = tonumber(data and data.id or 0) or 0
    local grade = tonumber(data and data.grade or 0) or 0
    if id <= 0 then cb("invalid") return end
    TriggerServerEvent("qb_policeboss:SetGrade", id, grade)
    cb("ok")
end)

RegisterNUICallback("boss_promote", function(data, cb)
    local id = tonumber(data and data.id or 0) or 0
    if id <= 0 then cb("invalid") return end
    TriggerServerEvent("qb_policeboss:Promote", id)
    cb("ok")
end)

RegisterNUICallback("boss_demote", function(data, cb)
    local id = tonumber(data and data.id or 0) or 0
    if id <= 0 then cb("invalid") return end
    TriggerServerEvent("qb_policeboss:Demote", id)
    cb("ok")
end)

RegisterNUICallback("boss_toggleDuty", function(data, cb)
    local id = tonumber(data and data.id or 0) or 0
    if id <= 0 then cb("invalid") return end
    TriggerServerEvent("qb_policeboss:SetDuty", id, data.duty)
    cb("ok")
end)

RegisterNUICallback("boss_fire", function(data, cb)
    local id = tonumber(data and data.id or 0) or 0
    if id <= 0 then cb("invalid") return end
    TriggerServerEvent("qb_policeboss:Fire", id)
    cb("ok")
end)

RegisterNUICallback("boss_pay", function(data, cb)
    local id     = tonumber(data and data.id or 0) or 0
    local amount = tonumber(data and data.amount or 0) or 0
    if id <= 0 or amount <= 0 then cb("invalid") return end
    TriggerServerEvent("qb_policeboss:Pay", id, amount)
    cb("ok")
end)

RegisterNUICallback("boss_notify", function(data, cb)
    local id  = tonumber(data and data.id or 0) or 0
    local msg = tostring(data and data.message or "")
    if id <= 0 or msg == "" then cb("invalid") return end
    TriggerServerEvent("qb_policeboss:NotifyPlayer", id, msg)
    cb("ok")
end)

RegisterCommand("policeboss", function()
    OpenBossUI()
end, false)

RegisterKeyMapping("policeboss", "Open Police Boss Menu", "keyboard", "F6")

RegisterNetEvent("qb_policeboss:client:Open", function()
    OpenBossUI()
end)

RegisterCommand("pdlogin", function()
    TriggerServerEvent("qb_policeboss:Attendance:Login")
end)

RegisterCommand("pdlogout", function()
    TriggerServerEvent("qb_policeboss:Attendance:Logout")
end)

CreateThread(function()
    if Config.Target and #Config.Target > 0 then
        for _, v in ipairs(Config.Target) do
            if exports.interact then
                exports.interact:AddInteraction({
                    coords      = v.coords,
                    distance    = v.distance or 2.0,
                    interactDst = 1.5,
                    id          = v.name or "police_boss_menu",
                    groups      = { [v.job or Config.JobName] = 0 },
                    options     = {
                        {
                            type  = "client",
                            event = v.event or "qb_policeboss:client:Open",
                            label = v.label or "Police Boss Menu",
                        }
                    }
                })
            else
                print("[qb_policeboss] WARNING: interact export not found for boss menu")
            end
        end
    end
end)

RegisterNetEvent("qb_policeboss:client:Notify", function(payload)
    Notification(payload)
end)

RegisterNUICallback("closeUI", function(_, cb)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = "hideUI" })
    cb("ok")
end)
