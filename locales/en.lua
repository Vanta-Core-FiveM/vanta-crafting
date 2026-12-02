local Translations = {
    menu = {
        header = 'Crafting',
        open = 'Use workbench',
        pickup = 'Pick up workbench',
    },
    prompt = {
        open = '[E] Workbench',
        pickup = ' · [G] Pick up',
    },
    progress = {
        crafting = 'Crafting %{amount}x %{item}',
        cancel_hint = '[X] Cancel',
    },
    success = {
        crafted = 'You crafted %{amount}x %{item}',
        xp = '+%{amount} %{type}',
        placed = 'Workbench placed',
        picked_up = 'You picked up the workbench',
    },
    error = {
        too_far = 'You are too far from the workbench',
        not_enough = "You don't have enough materials",
        invalid_amount = 'Enter an amount from 1 to %{max}',
        locked = 'You need %{xp} reputation to craft this',
        busy = 'You are already crafting',
        no_space = "You don't have room for that",
        in_vehicle = "You can't put a workbench down in a vehicle",
        bench_limit = 'You already have a workbench out',
        not_yours = "That isn't your workbench",
        failed = 'Crafting failed, you lost %{amount}x %{item}',
        wrong_job = "You can't use this workbench",
        cancelled = 'You stopped crafting',
    },
}

Lang = Lang or Locale:new({
    phrases = Translations,
    warnOnMissing = true
})
