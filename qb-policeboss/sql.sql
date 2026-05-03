CREATE TABLE IF NOT EXISTS job_budgets (
    id INT AUTO_INCREMENT PRIMARY KEY,
    job_key VARCHAR(60) UNIQUE,
    amount BIGINT NOT NULL DEFAULT 0
);

INSERT IGNORE INTO job_budgets (job_key, amount) VALUES ('police', 0);

CREATE TABLE IF NOT EXISTS police_attendance (
    id INT AUTO_INCREMENT PRIMARY KEY,
    citizenid VARCHAR(50) NOT NULL,
    name VARCHAR(120) NOT NULL,
    action ENUM('login','logout','duty_on','duty_off','note','pay','hire','fire','promote','demote','setgrade') NOT NULL,
    meta JSON NULL,
    occurred_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
