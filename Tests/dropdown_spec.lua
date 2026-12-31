local Helpers = dofile("Tests/helpers.lua")

local function Selected(dropdown)
    dropdown:GenerateMenu()
    local result = {}
    for _, item in ipairs(dropdown.menuItems) do
        if item.isSelected(item.data) then table.insert(result, item.text) end
    end
    return result
end

for _, client in ipairs(Helpers.clients) do
    describe(client.name .. " settings dropdowns", function()
        local env, addon
        before_each(function()
            env = Helpers.loadAddon({ client = client })
            addon = env.addon
        end)

        it("mark exactly the saved option, including Never and false", function()
            local never = "|cffff0000Never"
            assert.same({ never }, Selected(env.DCI_Config_Dropdown_ConfirmMinQuality))
            assert.equals(never, env.DCI_Config_Dropdown_ConfirmMinQuality.Text:GetText())
            assert.same({ "Item Name + Selected Price" }, Selected(env.DCI_Config_Dropdown_ShowBothPrices))

            local quality = env.DCI_Config_Dropdown_ConfirmMinQuality
            quality:Choose("|cff9d9d9dQuality 0")
            assert.equals(0, addon.db.ConfirmMinQuality)
            assert.same({ "|cff9d9d9dQuality 0" }, Selected(quality))
            quality:Choose(never)
            assert.is_nil(addon.db.ConfirmMinQuality)
            assert.equals(never, quality.Text:GetText())
        end)

        it("follow settings changed by a profile reset", function()
            local dropdown = env.DCI_Config_Dropdown_MaxQuality
            dropdown:Choose("|cffa335eeQuality 4")
            assert.equals(4, addon.db.MaxQuality)
            addon.ResetProfile()
            assert.equals("|cff1eff00Quality 2", dropdown.Text:GetText())
        end)

        it("show the first option for a saved value that is no longer listed", function()
            addon.db.AuctionPriceSource = "Removed addon"
            addon.UpdateDCISettings()
            assert.equals("Automatic", env.DCI_Config_Dropdown_AuctionPriceSource.Text:GetText())
        end)

        it("mark the active profile and keep copy and delete as plain actions", function()
            local first = addon.Profiles:GetCurrentProfile()
            assert.same({ first }, Selected(env.DCI_ProfileSelect))
            addon.CreateProfile("Second")
            assert.equals("Second", env.DCI_ProfileSelect.Text:GetText())
            env.DCI_ProfileSelect:Choose(first)
            assert.equals(first, addon.Profiles:GetCurrentProfile())
            assert.equals(first, env.DCI_ProfileSelect.Text:GetText())
            env.DCI_ProfileCopy:GenerateMenu()
            assert.is_nil(env.DCI_ProfileCopy.menuItems[1].isSelected)
            assert.equals("Copy from", env.DCI_ProfileCopy.Text:GetText())
        end)
    end)

    describe(client.name .. " loot slot types", function()
        it("takes money, currency and quest loot first and compares only items", function()
            local env = Helpers.loadAddon({ client = client })
            env.addItem(10, 5)
            env.loot = {
                { name = "Item 10", link = env.items[10].link },
                { name = "Money", kind = 2 },
                { name = "Currency", kind = 3 },
                { name = "Quest", quest = true, link = "item:20:0" },
            }
            local items = env.addon.GetSortedLootWindowItems()
            assert.equals(1, #items)
            assert.equals(10, items[1].itemID)
            env.addon.TakeItemsFromLootWindow()
            assert.same({ 2, 3, 4, 1 }, env.looted)
        end)
    end)
end
