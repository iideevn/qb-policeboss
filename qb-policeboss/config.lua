Config = {}

Config.JobName = "police"

Config.MinBossGrade = 9

Config.MinGrade = 0
Config.MaxGrade = 12

Config.BudgetKey = "police"

Config.Target = {
    {
        coords = vector3(483.56317138672, -992.59356689453, 36.676414489746),
        distance = 2.0,
        name = "police_boss_menu",
        label = "Police Boss Menu",
        job = "police",
        event = "qb_policeboss:client:Open",
    }
}

Config.RankOptions = {
    { label = 'Cadet',               grade = 0  },
    { label = 'Officer I',           grade = 1  },
    { label = 'Officer II',          grade = 2  },
    { label = 'Officer III',         grade = 3  },
    { label = 'Sergeant',            grade = 4  },
    { label = 'Lieutenant',          grade = 5  },
    { label = 'Captain',             grade = 6  },
    { label = 'Commander',           grade = 7  },
    { label = 'Assistant Chief',     grade = 8  },
    { label = 'Deputy Chief',        grade = 9  },
    { label = 'Chief Inspector',     grade = 10 },
    { label = 'Deputy Commissioner', grade = 11 },
    { label = 'Chief of Police',     grade = 12 },
}
