return {
  {
    "mfussenegger/nvim-dap",
    dependencies = {
      "rcarriga/nvim-dap-ui",
      "nvim-neotest/nvim-nio",
    },
    keys = {
      { "<leader>db", function() require("dap").toggle_breakpoint() end, desc = "DAP Toggle Breakpoint" },
      { "<leader>dB", function() require("dap").set_breakpoint(vim.fn.input("Condition: ")) end, desc = "DAP Conditional Breakpoint" },
      { "<leader>dc", function() require("dap").continue() end, desc = "DAP Continue / Start" },
      { "<leader>di", function() require("dap").step_into() end, desc = "DAP Step Into" },
      { "<leader>do", function() require("dap").step_over() end, desc = "DAP Step Over" },
      { "<leader>dO", function() require("dap").step_out() end, desc = "DAP Step Out" },
      { "<leader>dr", function() require("dap").repl.toggle() end, desc = "DAP Toggle REPL" },
      { "<leader>dq", function() require("dap").terminate() end, desc = "DAP Terminate" },
      { "<leader>du", function() require("dapui").toggle() end, desc = "DAP Toggle UI" },
    },
    config = function()
      local dap = require("dap")
      local dapui = require("dapui")

      local adapter_cmd = vim.fn.exepath("lldb-dap")
      if adapter_cmd == "" then
        adapter_cmd = vim.fn.exepath("lldb-vscode")
      end

      dap.adapters.lldb = {
        type = "executable",
        command = adapter_cmd ~= "" and adapter_cmd or "lldb-dap",
        name = "lldb",
      }

      local c_config = {
        {
          name = "Launch C binary (lldb)",
          type = "lldb",
          request = "launch",
          program = function()
            return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/", "file")
          end,
          cwd = "${workspaceFolder}",
          stopOnEntry = false,
          args = {},
        },
      }

      dap.configurations.c = c_config
      dap.configurations.cpp = c_config

      dapui.setup({
        layouts = {
          {
            elements = {
              { id = "scopes", size = 0.45 },
              { id = "breakpoints", size = 0.2 },
              { id = "stacks", size = 0.2 },
              { id = "watches", size = 0.15 },
            },
            size = 38,
            position = "left",
          },
          {
            elements = {
              { id = "repl", size = 0.5 },
              { id = "console", size = 0.5 },
            },
            size = 10,
            position = "bottom",
          },
        },
      })

      dap.listeners.after.event_initialized["dapui_config"] = function()
        dapui.open()
      end
      dap.listeners.before.event_terminated["dapui_config"] = function()
        dapui.close()
      end
      dap.listeners.before.event_exited["dapui_config"] = function()
        dapui.close()
      end
    end,
  },
}