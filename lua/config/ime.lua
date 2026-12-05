-- English IM outside of text input; Insert and Terminal mode each restore their own last IM

---@class ImeBackend
---@field query_cmd string[]
---@field switch_cmd fun(im: string): string[]
---@field english string

---@return ImeBackend?
local function detect_backend()
    if vim.fn.has("mac") == 1 then
        if vim.fn.executable("macism") == 1 then
            return {
                query_cmd = { "macism" },
                switch_cmd = function(im)
                    return { "macism", im }
                end,
                english = "com.apple.keylayout.ABC",
            }
        end
    elseif vim.fn.executable("fcitx5-remote") == 1 then
        return {
            query_cmd = { "fcitx5-remote", "-n" },
            switch_cmd = function(im)
                return { "fcitx5-remote", "-s", im }
            end,
            english = "keyboard-us",
        }
    elseif vim.fn.executable("ibus") == 1 then
        return {
            query_cmd = { "ibus", "engine" },
            switch_cmd = function(im)
                return { "ibus", "engine", im }
            end,
            english = "xkb:us::eng",
        }
    end
end

local M = {}

---@param backend ImeBackend
local function start(backend)
    ---@type table<"insert" | "term", string>
    local last_im = {}
    -- Switches run one at a time; only the latest queued target is kept
    local switching, queued ---@type string?, string?
    local switch ---@type fun(im: string)

    local function on_exit()
        switching = nil
        local next_im = queued
        queued = nil
        if next_im then
            switch(next_im)
        end
    end

    ---@param im string
    function switch(im)
        if switching then
            queued = im
            return
        end
        switching = im
        local ok = pcall(
            vim.system,
            backend.switch_cmd(im),
            { timeout = 1000 },
            vim.schedule_wrap(on_exit)
        )
        if not ok then
            on_exit()
        end
    end

    ---@return string?
    local function current_im()
        if switching then
            return queued or switching
        end
        local ok, job = pcall(vim.system, backend.query_cmd, { text = true })
        local result = ok and job:wait(1000)
        if result and result.code == 0 and result.stdout then
            return vim.trim(result.stdout)
        end
    end

    local function to_english()
        -- Skip if still typing, e.g. after `<C-o>:` in Insert mode
        vim.schedule(function()
            if not vim.api.nvim_get_mode().mode:match("^[iRt]") then
                switch(backend.english)
            end
        end)
    end

    local group = vim.api.nvim_create_augroup("MyIme", { clear = true })
    local function on(event, callback)
        vim.api.nvim_create_autocmd(event, { group = group, callback = callback })
    end

    for mode, events in pairs({
        insert = { enter = "InsertEnter", leave = "InsertLeave" },
        term = { enter = "TermEnter", leave = "TermLeave" },
    }) do
        on(events.enter, function()
            switch(last_im[mode] or backend.english)
        end)
        on(events.leave, function()
            last_im[mode] = current_im() or last_im[mode]
            switch(backend.english)
        end)
    end

    on({ "UIEnter", "FocusGained", "CmdlineLeave" }, to_english)
end

function M.setup()
    local backend = detect_backend()
    if backend then
        start(backend)
    end
end

return M
