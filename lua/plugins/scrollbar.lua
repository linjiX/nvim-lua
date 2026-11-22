return {
    "petertriho/nvim-scrollbar",
    -- The gitsigns provider reads the hunks of a loaded gitsigns
    dependencies = { "lewis6991/gitsigns.nvim" },
    opts = {
        -- A keyed table adds to the defaults, which cover the terminal and the pickers
        exclude = {
            buftypes = { nofile = true, prompt = true },
            filetypes = { fugitiveblame = true },
        },
        providers = { gitsigns = true },
    },
}
