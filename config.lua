Config = {}

-- vanta-target interactions (on by default; `setr UseTarget false` in server.cfg for [E] prompts)
Config.UseTarget = GetConvar('UseTarget', 'true') ~= 'false' and GetResourceState('vanta-target') ~= 'missing'

Config.ImageBasePath = 'nui://vanta-inventory/html/images/'

-- ── Crafting ───────────────────────────────────────────────────────────────
Config.UseDistance = 3.0                      -- how close to a bench you must stand (checked on the server)
Config.MaxAmount = 10                         -- most of one recipe you can craft in one go
Config.CraftTime = { min = 2000, max = 5000 } -- ms per item; the server rolls it
Config.SkillCheck = 'easy'                    -- 'easy' | 'medium' | 'hard', or false for no skill check
Config.FailLoss = true                        -- failing the skill check loses some of one material (the server picks)

-- ── Placed benches (the item_bench / attachment_bench items) ───────────────
Config.MaxPlacedBenches = 1                   -- per character
Config.SaveBenches = true                     -- placed benches survive a restart (stored in the resource's KVP)

-- ── Fixed benches (optional) ───────────────────────────────────────────────
-- Benches that are always there. `job` (a name or a list of names) limits who can use one; `prop = false`
-- for a spot that already has a bench in the map.
Config.Locations = {
    -- { bench = 'item_bench', coords = vector4(-1146.6, -2002.1, 13.2, 135.0), job = 'mechanic' },
}

-- ── Recipes ────────────────────────────────────────────────────────────────
-- Each bench is also the name of its item. Recipes only live here, on the server: the client never sends a
-- recipe, only which one (by its number) and how many.
-- xpType is the reputation (metadata.rep) the bench uses: xpRequired to craft a recipe, xpGain per item made.
-- A recipe can have `amount = n` to make n items per craft (default 1).
Config.Benches = {
    item_bench = {
        label = 'Workbench',
        object = `prop_tool_bench02`,
        xpType = 'craftingrep',
        recipes = {
            {
                item = 'lockpick',
                xpRequired = 0,
                xpGain = 1,
                requiredItems = {
                    { item = 'metalscrap', amount = 22 },
                    { item = 'plastic',    amount = 32 }
                }
            },
            {
                item = 'screwdriverset',
                xpRequired = 0,
                xpGain = 2,
                requiredItems = {
                    { item = 'metalscrap', amount = 30 },
                    { item = 'plastic',    amount = 42 }
                }
            },
            {
                item = 'electronickit',
                xpRequired = 0,
                xpGain = 3,
                requiredItems = {
                    { item = 'metalscrap', amount = 30 },
                    { item = 'plastic',    amount = 45 },
                    { item = 'aluminum',   amount = 28 }
                }
            },
            {
                item = 'radioscanner',
                xpRequired = 0,
                xpGain = 4,
                requiredItems = {
                    { item = 'electronickit', amount = 2 },
                    { item = 'plastic',       amount = 52 },
                    { item = 'steel',         amount = 40 }
                }
            },
            {
                item = 'gatecrack',
                xpRequired = 110,
                xpGain = 5,
                requiredItems = {
                    { item = 'metalscrap',    amount = 10 },
                    { item = 'plastic',       amount = 50 },
                    { item = 'aluminum',      amount = 30 },
                    { item = 'iron',          amount = 17 },
                    { item = 'electronickit', amount = 2 }
                }
            },
            {
                item = 'handcuffs',
                xpRequired = 160,
                xpGain = 6,
                requiredItems = {
                    { item = 'metalscrap', amount = 36 },
                    { item = 'steel',      amount = 24 },
                    { item = 'aluminum',   amount = 28 }
                }
            },
            {
                item = 'repairkit',
                xpRequired = 200,
                xpGain = 7,
                requiredItems = {
                    { item = 'metalscrap', amount = 32 },
                    { item = 'steel',      amount = 43 },
                    { item = 'plastic',    amount = 61 }
                }
            },
            {
                item = 'pistol_ammo',
                xpRequired = 250,
                xpGain = 8,
                requiredItems = {
                    { item = 'metalscrap', amount = 50 },
                    { item = 'steel',      amount = 37 },
                    { item = 'copper',     amount = 26 }
                }
            },
            {
                item = 'ironoxide',
                xpRequired = 300,
                xpGain = 9,
                requiredItems = {
                    { item = 'iron',  amount = 60 },
                    { item = 'glass', amount = 30 }
                }
            },
            {
                item = 'aluminumoxide',
                xpRequired = 300,
                xpGain = 10,
                requiredItems = {
                    { item = 'aluminum', amount = 60 },
                    { item = 'glass',    amount = 30 }
                }
            },
            {
                item = 'armor',
                xpRequired = 350,
                xpGain = 11,
                requiredItems = {
                    { item = 'iron',     amount = 33 },
                    { item = 'steel',    amount = 44 },
                    { item = 'plastic',  amount = 55 },
                    { item = 'aluminum', amount = 22 }
                }
            },
            {
                item = 'drill',
                xpRequired = 1750,
                xpGain = 12,
                requiredItems = {
                    { item = 'iron',             amount = 50 },
                    { item = 'steel',            amount = 50 },
                    { item = 'screwdriverset',   amount = 3 },
                    { item = 'advancedlockpick', amount = 2 }
                }
            },
        }
    },
    attachment_bench = {
        label = 'Attachment workbench',
        object = `prop_tool_bench02_ld`,
        xpType = 'attachmentcraftingrep',
        recipes = {
            {
                item = 'clip_attachment',
                xpRequired = 0,
                xpGain = 10,
                requiredItems = {
                    { item = 'metalscrap', amount = 140 },
                    { item = 'steel',      amount = 250 },
                    { item = 'rubber',     amount = 60 }
                }
            },
            {
                item = 'suppressor_attachment',
                xpRequired = 0,
                xpGain = 10,
                requiredItems = {
                    { item = 'metalscrap', amount = 165 },
                    { item = 'steel',      amount = 285 },
                    { item = 'rubber',     amount = 75 }
                }
            },
            {
                item = 'drum_attachment',
                xpRequired = 0,
                xpGain = 10,
                requiredItems = {
                    { item = 'metalscrap', amount = 230 },
                    { item = 'steel',      amount = 365 },
                    { item = 'rubber',     amount = 130 }
                }
            },
            {
                item = 'smallscope_attachment',
                xpRequired = 0,
                xpGain = 10,
                requiredItems = {
                    { item = 'metalscrap', amount = 255 },
                    { item = 'steel',      amount = 390 },
                    { item = 'rubber',     amount = 145 }
                }
            },
        }
    }
}
