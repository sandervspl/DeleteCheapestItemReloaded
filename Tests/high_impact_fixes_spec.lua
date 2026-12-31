local Helpers = dofile("Tests/helpers.lua")

-- item:id:enchant:gem1:gem2:gem3:gem4:suffix:unique:level:spec
local function Link(id, name, enchant, suffix, unique, level)
    return string.format("|cffffffff|Hitem:%d:%s:::::%s:%s:%s:|h[%s]|h|r", id, enchant, suffix, unique, level, name)
end

for _, client in ipairs(Helpers.clients) do
    describe(client.name .. " item variants", function()
        local env
        before_each(function()
            env = Helpers.loadAddon({ client = client })
            env.addItem(10, 5, { name = "Cape" })
        end)

        it("lists random suffixes separately under their full names", function()
            local bear = Link(10, "Cape of the Bear", "", "1", "11", "20")
            local owl = Link(10, "Cape of the Owl", "", "2", "12", "20")
            -- Alternate the copies: equal variants must still end up adjacent and merge.
            for slot, link in ipairs({ bear, owl, bear, owl }) do env.putItem(0, slot, 10, { hyperlink = link }) end
            local names = {}
            for _, item in ipairs(env.addon.GetSortedBagItems()) do table.insert(names, item.name) end
            assert.same({ "Cape of the Bear", "Cape of the Owl" }, names)
        end)

        it("separates enchanted copies but merges copies that only differ by unique ID or level", function()
            env.putItem(0, 1, 10, { hyperlink = Link(10, "Cape", "", "", "11", "20") })
            env.putItem(0, 2, 10, { hyperlink = Link(10, "Cape", "", "", "99", "21") })
            assert.equals(1, #env.addon.GetSortedBagItems())
            env.putItem(0, 3, 10, { hyperlink = Link(10, "Cape", "900", "", "11", "20") })
            assert.equals(2, #env.addon.GetSortedBagItems())
        end)

        it("shows the tooltip of the exact bag slot", function()
            env.putItem(2, 3, 10)
            env.SlashCmdList.DCI()
            local shown
            env.GameTooltip.SetBagItem = function(_, bag, slot) shown = { bag, slot } end
            env.DCI_ItemIcon1:Fire("OnEnter")
            assert.same({ 2, 3 }, shown)
            shown = nil
            env.DCI_DeleteButton1:Fire("OnEnter")
            assert.same({ 2, 3 }, shown)
        end)
    end)

    describe(client.name .. " bag changes under the mouse", function()
        local env
        before_each(function()
            env = Helpers.loadAddon({ client = client })
            env.addItem(5, 1)
            env.addItem(10, 5)
            env.addItem(20, 9)
            env.putItem(0, 1, 10)
            env.putItem(0, 2, 20)
            env.SlashCmdList.DCI()
        end)

        it("drops the ignore overlay when its row disappears", function()
            env.DCI_ItemIcon2:Fire("OnEnter")
            env.bags[0].slots[2] = nil
            env.fire("BAG_UPDATE", 0)
            assert.is_false(env.DCI_IgnoreButton:IsShown())
        end)

        it("drops the ignore overlay when its row gets another item", function()
            env.DCI_ItemIcon1:Fire("OnEnter")
            env.putItem(0, 3, 5)
            env.fire("BAG_UPDATE", 0)
            assert.is_false(env.DCI_IgnoreButton:IsShown())
        end)

        it("keeps the overlay on an unchanged row and ignores that item", function()
            env.DCI_ItemIcon1:Fire("OnEnter")
            env.fire("BAG_UPDATE", 0)
            assert.is_true(env.DCI_IgnoreButton:IsShown())
            env.DCI_IgnoreButton:Fire("OnClick")
            assert.same({ 10 }, env.addon.Character.IgnoredItems)
        end)

        it("refreshes the delete tooltip until the mouse leaves", function()
            env.DCI_DeleteButton1:Fire("OnEnter")
            local slots = {}
            env.GameTooltip.SetBagItem = function(_, _, slot) table.insert(slots, slot) end
            env.putItem(0, 3, 5)
            env.fire("BAG_UPDATE", 0)
            assert.same({ 3 }, slots)
            env.DCI_DeleteButton1:Fire("OnLeave")
            env.fire("BAG_UPDATE", 0)
            assert.same({ 3 }, slots)
        end)
    end)

    describe(client.name .. " Open All mail with full bags", function()
        it("never takes attachments from cash-on-delivery or GM mail", function()
            local env = Helpers.loadAddon({ client = client })
            env.putItem(0, 1, 10)
            env.bags[0].size = 1
            env.CreateFrame("Button", "OpenAllMail")
            local mail = { { cod = 500 }, { cod = 0 }, { cod = 0, isGM = true } }
            env.GetInboxHeaderInfo = function(i)
                local entry = mail[i]
                if entry then
                    return 1, 1, "Sender", "Subject", 0, entry.cod, 30, 1, false, false, false, true, entry.isGM
                end
            end
            local taken = {}
            env.TakeInboxItem = function(i) taken[i] = (taken[i] or 0) + 1 end
            env.fire("MAIL_SHOW")
            env.OpenAllMail:Fire("OnClick")
            assert.same({ [2] = 12 }, taken)
            mail, taken = {}, {}
            env.OpenAllMail:Fire("OnClick")
            assert.same({}, taken)
        end)
    end)

    describe(client.name .. " quest rewards", function()
        it("handles an auxForever price arriving before the item data", function()
            local env = Helpers.loadAddon({ client = client, beforeLoad = function(e)
                e.AuxForeverAPI = { GetLatestPrice = function() return 100 end }
            end })
            local item = env.addItem(10, 1, { pending = true, quality = 1 })
            env.rewards = { { name = "Reward", itemID = 10, link = item.link } }
            local reward = env.addon.GetQuestRewardWindowItems()[1]
            assert.equals(95, reward.bestPriceTotal)
            assert.equals(env.addon.PRICE_TYPE_AUCTION, reward.bestPriceType)
        end)
    end)

    if not client.scrollBoxLoot then
        describe(client.name .. " bag frames", function()
            it("follow the inventory without BAG_OPEN or BAG_CLOSED", function()
                local env = Helpers.loadAddon({ client = client, saved = { Auto_Inventory = true } })
                env.putItem(0, 1, 10)
                env.runTimers()
                assert.is_false(env.DCIFrame:IsShown())
                env.openBags[0] = true
                env.ContainerFrame1:Show()
                env.runTimers()
                assert.is_true(env.DCIFrame:IsShown())
                env.openBags[0] = nil
                env.ContainerFrame1:Hide()
                env.runTimers()
                assert.is_false(env.DCIFrame:IsShown())
            end)

            it("do nothing while the option is off", function()
                local env = Helpers.loadAddon({ client = client })
                env.putItem(0, 1, 10)
                env.openBags[0] = true
                env.ContainerFrame1:Show()
                env.runTimers()
                assert.is_false(env.DCIFrame:IsShown())
            end)
        end)
    end
end
