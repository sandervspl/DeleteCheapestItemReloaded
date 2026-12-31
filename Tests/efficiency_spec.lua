local Helpers = dofile("Tests/helpers.lua")

-- Counts full list rebuilds, the expensive part of a window refresh.
local function CountRebuilds(env)
    local counter = { count = 0 }
    local original = env.addon.GetSortedBagItems
    env.addon.GetSortedBagItems = function(...)
        counter.count = counter.count + 1
        return original(...)
    end
    return counter
end

for _, client in ipairs(Helpers.clients) do
    describe(client.name .. " refresh cost", function()
        it("creates no window and no rows until the window is first shown", function()
            local env = Helpers.loadAddon({ client = client })
            env.putItem(0, 1, 10)
            assert.is_nil(env.DCI_TitleText)
            local rebuilds = CountRebuilds(env)
            env.addon.UpdateDCISettings()
            env.updateBags(0, 1)
            local checkbox = env.DCI_Config_Checkbox_HideSoulbound
            checkbox:SetChecked(false)
            checkbox:Fire("OnClick")
            assert.equals(0, rebuilds.count)
            assert.is_nil(env.DCI_Item1)
            env.SlashCmdList.DCI()
            assert.equals(1, rebuilds.count)
            assert.is_true(env.DCI_Item1:IsShown())
            assert.is_nil(env.DCI_Item2)
        end)

        it("shows current bags after changing while hidden", function()
            local env = Helpers.loadAddon({ client = client })
            env.putItem(0, 1, 10)
            env.putItem(0, 2, 20)
            env.SlashCmdList.DCI()
            env.SlashCmdList.DCI()
            env.bags[0].slots[2] = nil
            env.updateBags(0)
            env.SlashCmdList.DCI()
            assert.is_true(env.DCI_Item1:IsShown())
            assert.is_false(env.DCI_Item2:IsShown())
        end)

        it("rebuilds once when several bags change together", function()
            local env = Helpers.loadAddon({ client = client })
            env.putItem(0, 1, 10)
            env.SlashCmdList.DCI()
            local rebuilds = CountRebuilds(env)
            env.updateBags(0, 1, 2, 3, 4)
            assert.equals(1, rebuilds.count)
        end)

        it("rebuilds once for a burst of item data", function()
            local env = Helpers.loadAddon({ client = client })
            for id = 1, 5 do
                env.addItem(id, id, { pending = true })
                env.putItem(0, id, id)
            end
            env.SlashCmdList.DCI()
            local rebuilds = CountRebuilds(env)
            for id = 1, 5 do
                env.items[id].pending = false
                env.fire("GET_ITEM_INFO_RECEIVED", id, true)
            end
            env.runTimers()
            assert.equals(1, rebuilds.count)
            assert.is_true(env.DCI_Item5:IsShown())
            env.fire("GET_ITEM_INFO_RECEIVED", 1, true)
            env.runTimers()
            assert.equals(2, rebuilds.count)
        end)

        it("lists more than 100 items, reusing rows and their handlers", function()
            local env = Helpers.loadAddon({ client = client })
            env.bags[0] = { size = 120, slots = {} }
            for id = 1, 120 do
                env.addItem(id, id)
                env.putItem(0, id, id)
            end
            env.SlashCmdList.DCI()
            assert.is_true(env.DCI_Item120:IsShown())
            local click, frames = env.DCI_DeleteButton1:GetScript("OnClick"), #env.frames
            env.bags[0].slots[1] = nil
            env.updateBags(0)
            assert.equals(click, env.DCI_DeleteButton1:GetScript("OnClick"))
            assert.equals(frames, #env.frames)
            assert.is_false(env.DCI_Item120:IsShown())
            env.DCI_DeleteButton1:Fire("OnClick")
            assert.same({ 2 }, env.deleted)
        end)

        it("formats debug text only while debug output is on", function()
            local env = Helpers.loadAddon({ client = client })
            local dumps, dump = 0, env.addon.dump
            env.addon.dump = function(...) dumps = dumps + 1 return dump(...) end
            env.putItem(0, 1, 10)
            env.SlashCmdList.DCI()
            env.fire("MAIL_SHOW")
            assert.equals(0, dumps)
            env.addon.DebugOutput = 1
            env.fire("MAIL_SHOW")
            assert.is_truthy(table.concat(env.messages, "\n"):find("***** MAIL_SHOW - nil", 1, true))
        end)

        it("runs no per-frame script", function()
            local env = Helpers.loadAddon({ client = client, saved = { Auto_Inventory = true } })
            env.SlashCmdList.DCI()
            for _, frame in ipairs(env.frames) do assert.is_nil(frame.scripts.OnUpdate) end
        end)
    end)
end
