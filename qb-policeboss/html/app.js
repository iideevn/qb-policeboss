let bossData = {
    budget: 0,
    employees: [],
    ranks: []
};

let selectedEmployee = null;

const resourceName = (typeof GetParentResourceName === "function")
    ? GetParentResourceName()
    : "qb_policeboss";

function postNUI(name, data = {}) {
    $.post(`https://${resourceName}/${name}`, JSON.stringify(data));
}

function openBossUI(data) {
    bossData.budget    = data.budget || 0;
    bossData.employees = data.employees || [];
    bossData.ranks     = data.ranks || [];

    $("#boss-balance").text(`${bossData.budget}$`);
    $("#boss-employees-count").text(bossData.employees.length);

    $("#hire-rank").empty();
    bossData.ranks.forEach(function (r) {
        const opt = `<option value="${r.grade}">${r.label} (${r.grade})</option>`;
        $("#hire-rank").append(opt);
    });

    renderEmployees();

    $(".boss-employee-view").hide();
    $(".boss-main-view").show();
    $(".boss-container").fadeIn(120);
}

function refreshBossUI(data) {
    if (data.budget != null) {
        bossData.budget = data.budget;
        $("#boss-balance").text(`${bossData.budget}$`);
    }
    if (data.employees) {
        bossData.employees = data.employees;
        $("#boss-employees-count").text(bossData.employees.length);
        renderEmployees();
    }

    if (selectedEmployee) {
        const fresh = bossData.employees.find(function (e) {
            return e.citizenid === selectedEmployee.citizenid;
        });
        if (fresh) {
            selectedEmployee = fresh;
            fillEmployeeDetail(selectedEmployee);
        }
    }
}

function renderEmployees() {
    const list = $("#emp-list");
    list.empty();

    if (!bossData.employees.length) {
        list.append('<div class="emp-empty">No employees found.</div>');
        return;
    }

    bossData.employees.forEach(function (emp) {
        const online = emp.source != null;
        const duty   = emp.onduty;
        const dutyText = online ? (duty ? "On duty" : "Off duty") : "Offline";

        const row = $(`
            <div class="emp-row ${online ? "emp-row-online" : "emp-row-offline"}">
                <div class="emp-main">
                    <span class="emp-name">${emp.name || "Unknown"}</span>
                    <span class="emp-meta">
                        CID: ${emp.citizenid || "N/A"}
                        • ${emp.grade_label || "Grade"} (${emp.grade_level || 0})
                        • ${dutyText}
                    </span>
                </div>
            </div>
        `);

        row.data("emp", emp);
        list.append(row);
    });
}

function fillEmployeeDetail(emp) {
    if (!emp) return;

    const online = emp.source != null;
    const duty   = emp.onduty;

    const dutyText = online ? (duty ? "On duty" : "Off duty") : "Offline";

    $("#empdetail-name").text(emp.name || "Unknown");
    $("#empdetail-cid").text(`CID: ${emp.citizenid || "N/A"}`);
    $("#empdetail-rank").text(
        `${emp.grade_label || "Grade"} (${emp.grade_level || 0})`
    );
    $("#empdetail-duty")
        .text(dutyText)
        .removeClass("online offline")
        .addClass(online ? (duty ? "online" : "offline") : "offline");

    $("#empdetail-sub").text(online ? "Player is online" : "Player is offline");

    if (online) {
        $("#empdetail-offline-hint").hide();
    } else {
        $("#empdetail-offline-hint").show();
    }

    const sel = $("#empdetail-rank-select");
    sel.empty();
    bossData.ranks.forEach(function (r) {
        const opt = $("<option>")
            .val(r.grade)
            .text(`${r.label} (${r.grade})`);

        if (parseInt(r.grade) === parseInt(emp.grade_level || 0)) {
            opt.prop("selected", true);
        }

        sel.append(opt);
    });
}

function openEmployeeDetail(emp) {
    selectedEmployee = emp;
    fillEmployeeDetail(emp);

    $(".boss-main-view").hide();
    $(".boss-employee-view").show();
}

function requireOnline() {
    if (!selectedEmployee || !selectedEmployee.source) {
        showNotify("Notification", "Player must be online to manage.", "error");
        return false;
    }
    return true;
}

function showNotify(title, text, type = "info", time = 4000) {
    const root = $("#notify-root");
    root.show();

    const el = $(`
        <div class="notification ${type}">
            <div class="n-title">${title}</div>
            <div class="n-text">${text}</div>
        </div>
    `);
    root.append(el);

    setTimeout(() => {
        el.css("animation", "notif-out 0.2s ease forwards");
        setTimeout(() => {
            el.remove();
            if (!root.children().length) root.hide();
        }, 180);
    }, time);
}

window.addEventListener("message", function (event) {
    const data = event.data || {};
    if (!data.action) return;

    if (data.action === "open") {
        openBossUI(data);
    } else if (data.action === "refresh") {
        refreshBossUI(data);
    } else if (data.action === "hide") {
        $(".boss-container").hide();
        selectedEmployee = null;
    } else if (data.action === "notify" && data.payload) {
        const p = data.payload;
        showNotify(p.title || "Notification", p.message || "", p.type || "info", p.time || 4000);
    }
});

$("#boss-close").on("click", function () {
    $(".boss-container").hide();
    postNUI("boss_close");
});

document.addEventListener("keydown", function (e) {
    if (e.key === "Escape") {
        $(".boss-container").hide();
        postNUI("boss_close");
    }
});

$("#btn-hire").on("click", function () {
    const id    = parseInt($("#hire-id").val());
    const grade = parseInt($("#hire-rank").val());

    if (!id || id <= 0 || isNaN(grade)) return;

    postNUI("boss_hireById", { id: id, grade: grade });
});

$("#btn-sendnote").on("click", function () {
    const id  = parseInt($("#note-id").val());
    const msg = ($("#note-text").val() || "").trim();
    if (!id || id <= 0 || msg === "") return;
    postNUI("boss_notify", { id: id, message: msg });
    $("#note-text").val("");
});

$("#btn-deposit").on("click", function () {
    const amount = parseInt($("#budget-deposit").val());
    if (!amount || amount <= 0) return;

    postNUI("boss_deposit", { amount: amount });
});

$("#btn-withdraw").on("click", function () {
    const amount = parseInt($("#budget-withdraw").val());
    if (!amount || amount <= 0) return;

    postNUI("boss_withdraw", { amount: amount });
});

$("#btn-refresh").on("click", function () {
    postNUI("boss_refresh");
});

$("#emp-list").on("click", ".emp-row", function () {
    const emp = $(this).data("emp");
    if (!emp) return;
    openEmployeeDetail(emp);
});

$("#empdetail-back").on("click", function () {
    selectedEmployee = null;
    $(".boss-employee-view").hide();
    $(".boss-main-view").show();
});

$("#empdetail-pay").on("click", function () {
    if (!requireOnline()) return;
    const amount = parseInt($("#empdetail-amount").val());
    if (!amount || amount <= 0) return;

    postNUI("boss_pay", { id: selectedEmployee.source, amount: amount });
});

$("#empdetail-promote").on("click", function () {
    if (!requireOnline()) return;
    postNUI("boss_promote", { id: selectedEmployee.source });
});

$("#empdetail-demote").on("click", function () {
    if (!requireOnline()) return;
    postNUI("boss_demote", { id: selectedEmployee.source });
});

$("#empdetail-setrank").on("click", function () {
    if (!requireOnline()) return;

    const grade = parseInt($("#empdetail-rank-select").val());
    if (grade == null || isNaN(grade)) return;

    postNUI("boss_setGrade", { id: selectedEmployee.source, grade: grade });
});

$("#empdetail-open-rankpicker").on("click", function () {
    if (!requireOnline()) return;
    openRankModal();
});

$("#rank-close").on("click", function () {
    closeRankModal();
});

function openRankModal() {
    const modal = $("#rank-modal");
    const list  = $("#rank-list");
    list.empty();

    bossData.ranks.forEach(function (r) {
        const item = $(`
            <div class="rank-item" data-grade="${r.grade}">
                <div class="r-left">
                    <div class="r-title">${r.label}</div>
                    <div class="r-sub">Set grade to ${r.grade}</div>
                </div>
                <div class="r-grade">#${r.grade}</div>
            </div>
        `);

        item.on("click", function () {
            const g = parseInt($(this).data("grade"));
            if (!requireOnline()) return;
            postNUI("boss_setGrade", { id: selectedEmployee.source, grade: g });
            closeRankModal();
        });

        list.append(item);
    });

    modal.show();
}


function closeRankModal() {
    $("#rank-modal").hide();
}

$("#empdetail-duty-btn").on("click", function () {
    if (!requireOnline()) return;
    const newDuty = !(selectedEmployee.onduty === true);
    postNUI("boss_toggleDuty", { id: selectedEmployee.source, duty: newDuty });
    selectedEmployee.onduty = newDuty;
    fillEmployeeDetail(selectedEmployee);
});

$("#empdetail-fire").on("click", function () {
    if (!requireOnline()) return;

    if (!confirm("Are you sure you want to fire this officer?")) return;

    postNUI("boss_fire", { id: selectedEmployee.source });

    bossData.employees = bossData.employees.filter(function (e) {
        return e.citizenid !== selectedEmployee.citizenid;
    });

    selectedEmployee = null;
    $(".boss-employee-view").hide();
    $(".boss-main-view").show();
    renderEmployees();
});
document.addEventListener("keydown", function (e) {
    if (e.key === "Escape") {
        if ($("#rank-modal").is(":visible")) {
            closeRankModal();
            return;
        }

        $(".boss-container").hide();
        postNUI("boss_close");
    }
});
