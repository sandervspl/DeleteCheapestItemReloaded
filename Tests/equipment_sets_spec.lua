local Helpers = dofile("Tests/helpers.lua")

local function listedSlots(addon)
    local slots = {}
    for _, item in ipairs(addon.GetSortedBagItems()) do table.insert(slots, item.bag .. ":" .. item.slot) end
    table.sort(slots)
    return slots
end

for _, client in ipairs(Helpers.clients) do
    describe(client.name .. " equipment set items", function()
        local env, addon
        before_each(function()
            env = Helpers.loadAddon({ client = client })
            addon = env.addon
            env.bags[0] = { size = 4, slots = {} }
            env.addItem(10, 10, { quality = 2 })
            env.putItem(0, 1, 10)
            -- A different stack size keeps the copies from collapsing into one row.
            env.putItem(0, 2, 10, { stackCount = 2 })
            env.addSetItem(1, 0, 1)
        end)

        if client.equipmentSets then
            it("hides only the exact copy saved in a set by default", function()
                assert.is_true(addon.db.HideEquipmentSetItems)
                assert.same({ "0:2" }, listedSlots(addon))
                assert.is_nil(addon.GetActionableBagItem(0, 1))
                assert.is_not_nil(addon.GetActionableBagItem(0, 2))
            end)

            it("lists set items again when the option is off", function()
                addon.db.HideEquipmentSetItems = false
                assert.same({ "0:1", "0:2" }, listedSlots(addon))
                assert.is_not_nil(addon.GetActionableBagItem(0, 1))
            end)

            it("ignores bank and empty set locations", function()
                env.equipmentSets[1] = { { isBank = true, isBags = true, bag = 0, slot = 2 }, {} }
                assert.same({ "0:1", "0:2" }, listedSlots(addon))
            end)

            it("adds the option to settings, saves it in profiles, and refreshes on set changes", function()
                assert.is_not_nil(env.DCI_Config_Checkbox_HideEquipmentSetItems)
                assert.is_true(env.DCIFrame.events.EQUIPMENT_SETS_CHANGED)
                addon.ToggleDCIFrame()
                local updates = 0
                local update = addon.UpdateDCIFrame
                addon.UpdateDCIFrame = function(...) updates = updates + 1 return update(...) end
                env.fire("EQUIPMENT_SETS_CHANGED")
                assert.equals(1, updates)
            end)
        else
            it("has no option and never hides items", function()
                assert.is_nil(env.DCI_Config_Checkbox_HideEquipmentSetItems)
                assert.is_nil(env.DCIFrame.events.EQUIPMENT_SETS_CHANGED)
                assert.is_false(addon.EquipmentSetsSupported())
                assert.same({ "0:1", "0:2" }, listedSlots(addon))
            end)
        end
    end)
end
