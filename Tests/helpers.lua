local Helpers = {}

Helpers.clients = {
    { name = "Classic Era", interface = 11509, branch = "classic_era", game = "vanilla" },
    { name = "Anniversary", interface = 20506, branch = "classic_anniversary", game = "tbc" },
    { name = "Mists", interface = 50504, branch = "classic", game = "mists", equipmentSets = true },
    { name = "Forever", interface = 16001, branch = "forever", game = "camelot", scrollBoxLoot = true, equipmentSets = true },
}

function Helpers.readFile(path)
    local file = assert(io.open(path, "r"))
    local contents = file:read("*a")
    file:close()
    return contents:gsub("\r\n", "\n")
end

-- Explicit frame methods: unknown methods fail, rather than silently succeeding.
function Helpers.loadAddon(options)
    options = options or {}
    local env = setmetatable({}, { __index = _G })
    env._G = env
    env.addon = {}
    env.addonName = options.addonName or "DeleteCheapestItem"
    env.client = options.client or Helpers.clients[1]
    env.bags, env.items, env.loot, env.looted, env.deleted, env.sold = {}, {}, {}, {}, {}, {}
    env.callbacks, env.hooks, env.messages = {}, {}, {}
    env.frames = {}
    env.timers, env.time = {}, 0
    env.openBags = {}
    env.DCI_DB = options.saved or {}
    env.DCI_ProfilesDB = options.profiles
    env.DCI_CharDB = options.character
    env.EllesmereUI = options.ellesmereUI
    env.SlashCmdList, env.StaticPopupDialogs, env.UISpecialFrames = {}, {}, {}
    env.NUM_BAG_SLOTS = 4
    env.NUM_TOTAL_EQUIPPED_BAG_SLOTS = env.client.scrollBoxLoot and 5 or 4
    env.YES, env.NO, env.DELETE, env.NEVER, env.ERROR_CAPS = "Yes", "No", "Delete", "Never", "Error"
    env.DELETE_ITEM = "Destroy %s?"
    env.RETRIEVING_ITEM_INFO = "Retrieving item information"
    env.ERR_INV_FULL = "Inventory is full"
    for quality = 0, 5 do env["ITEM_QUALITY" .. quality .. "_DESC"] = "Quality " .. quality end

    local methods = {}
    local newFrame
    for name in ("SetFrameStrata SetMovable SetOwner SetBackdropColor SetTextColor SetAlpha " ..
        "SetTexture SetVertexColor SetTexCoord SetBlendMode SetAllPoints StartMoving SetClampedToScreen " ..
        "AddDoubleLine AddLine ClearLines SetItemByID SetBagItem SetNumeric SetMaxLetters SetAutoFocus SetFocus ClearFocus SetCursorPosition EnableMouse " ..
        "SetFixedFrameStrata SetFixedFrameLevel RegisterForClicks RegisterForDrag SetHighlightTexture LockHighlight UnlockHighlight " ..
        "SetOrder SetDuration SetFromAlpha SetToAlpha SetStartDelay SetToFinalAlpha Stop Play"):gmatch("%S+") do
        methods[name] = function() end
    end
    function methods:SetScript(event, fn) self.scripts[event] = fn end
    function methods:SetFrameLevel(level) self.frameLevel = level end
    function methods:GetFrameLevel()
        return self.frameLevel or (self.parent and self.parent:GetFrameLevel() + 1) or 0
    end
    function methods:GetScript(event) return self.scripts[event] end
    function methods:HookScript(event, fn)
        local prior = self.scripts[event]
        self.scripts[event] = function(...)
            if prior then prior(...) end
            fn(...)
        end
    end
    function methods:Fire(event, ...)
        if self.scripts[event] then self.scripts[event](self, ...) end
    end
    function methods:Show()
        if not self.shown then self.shown = true; self:Fire("OnShow") end
    end
    function methods:Hide()
        if self.shown then self.shown = false; self:Fire("OnHide") end
    end
    function methods:IsShown() return self.shown end
    function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function methods:Enable() self.enabled = true; self:Fire("OnEnable") end
    function methods:Disable() self.enabled = false; self:Fire("OnDisable") end
    function methods:IsEnabled() return self.enabled end
    function methods:SetAtlas(atlas) self.atlas = atlas end
    function methods:SetChecked(value) self.checked = value end
    function methods:GetChecked() return self.checked end
    function methods:SetText(text) self.text = text end
    function methods:GetText() return self.text end
    -- Mirrors Blizzard_Menu: the selected radio names the closed dropdown, else its default text.
    function methods:SetDefaultText(text) self.defaultText = text; self:UpdateSelectionText() end
    function methods:UpdateSelectionText()
        self.text = self.defaultText
        for _, item in ipairs(self.menuItems or {}) do
            if item.isSelected and item.isSelected(item.data) then self.text = item.text end
        end
        self.Text:SetText(self.text)
    end
    function methods:GenerateMenu()
        local items = {}
        local function Add(item)
            item.enabled = true
            function item:SetEnabled(value) self.enabled = value end
            table.insert(items, item)
            return item
        end
        self.menu(self, {
            CreateButton = function(_, text, callback) return Add({ text = text, callback = callback }) end,
            CreateRadio = function(_, text, isSelected, onSelect, data)
                return Add({ text = text, isSelected = isSelected, data = data,
                    callback = function() onSelect(data) end })
            end,
        })
        self.menuItems = items
        self:UpdateSelectionText()
    end
    -- Opening regenerates the menu; a response refreshes the text.
    function methods:Choose(text)
        self:GenerateMenu()
        for _, item in ipairs(self.menuItems) do
            if item.text == text then
                assert(item.enabled, text .. " is disabled")
                item.callback()
                self:UpdateSelectionText()
                return
            end
        end
        error("No menu entry: " .. text)
    end
    function methods:SetFontObject(font) self.fontObject = font end
    function methods:SetJustifyH(value) self.justifyH = value end
    function methods:SetWordWrap(value) self.wordWrap = value end
    function methods:SetWidth(width) self:SetSize(width, self.height or 20) end
    function methods:GetWidth() return self.width or 100 end
    function methods:GetHeight() return self.height or 100 end
    function methods:GetParent() return self.parent end
    function methods:GetVertexColor() return 1, 1, 1 end
    function methods:GetCenter() return 100, 100 end
    function methods:GetEffectiveScale() return 1 end
    function methods:CreateAnimationGroup() return newFrame("AnimationGroup", nil, self) end
    function methods:CreateAnimation() return newFrame("Animation", nil, self) end
    function methods:SetSize(width, height)
        if self.sizing then
            width, height = math.max(width, self.minWidth), math.max(height, self.minHeight)
        end
        local changed = width ~= self.width or height ~= self.height
        self.width, self.height = width, height
        if changed then self:Fire("OnSizeChanged", width, height) end
    end
    function methods:GetSize() return self.width or 100, self.height or 20 end
    function methods:SetResizable(value) self.resizable = value end
    function methods:SetResizeBounds(width, height) self.minWidth, self.minHeight = width, height end
    function methods:StartSizing(point) self.sizing = point end
    function methods:StopMovingOrSizing() self.sizing = nil end
    function methods:SetPoint(...) self.point = { ... } end
    function methods:GetPoint() return unpack(self.point or { "TOPLEFT", nil, "TOPRIGHT", 6, -16 }) end
    function methods:ClearAllPoints() self.point = nil end
    function methods:GetName() return self.name end
    function methods:GetObjectType() return self.kind end
    function methods:GetID() return self.id end
    function methods:RegisterEvent(event) self.events[event] = true end
    function methods:UnregisterEvent(event) self.events[event] = nil end
    function methods:GetChildren() return unpack(self.children) end
    function methods:GetRegions() return unpack(self.regions) end
    function methods:CreateFontString(name)
        local region = newFrame("FontString", name)
        region.parent = self
        table.insert(self.regions, region)
        return region
    end
    methods.CreateTexture = methods.CreateFontString
    function methods:GetHighlightTexture() return newFrame("Texture") end
    function methods:SetScrollChild(child) self.scrollChild = child end
    function methods:SetVerticalScroll(value) self.scroll = value end
    function methods:SetupMenu(fn) self.menu = fn; self:GenerateMenu() end

    newFrame = function(kind, name, parent, template)
        local frame = setmetatable({ kind = kind, name = name, parent = parent, children = {}, regions = {}, scripts = {},
            events = {}, shown = true, enabled = true }, { __index = methods })
        table.insert(env.frames, frame)
        if name then env[name] = frame end
        if parent then table.insert(parent.children, frame) end
        if template == "UIPanelScrollFrameTemplate" then
            frame.ScrollBar = newFrame("Slider", name .. "ScrollBar", frame)
        elseif template == "WowStyle1DropdownTemplate" then
            frame.Text = newFrame("FontString")
        elseif template == "DefaultPanelFlatTemplate" then
            assert(env.client.game == "camelot", "Forever's frame template used on another client")
            frame.Bg = newFrame("Frame", nil, frame)
            frame.NineSlice = newFrame("Frame", nil, frame)
            frame.NineSlice:SetFrameLevel(500)
            frame.TitleContainer = newFrame("Frame", nil, frame)
            frame.TitleContainer:SetFrameLevel(510)
            frame.TitleContainer.TitleText = frame.TitleContainer:CreateFontString()
        elseif template == "BasicFrameTemplate" then
            frame.CloseButton = newFrame("Button", nil, frame, "UIPanelCloseButtonDefaultAnchors")
        elseif template == "UIPanelCloseButtonDefaultAnchors" then
            frame:SetFrameLevel(510)
            frame:SetPoint("TOPRIGHT", env.client.game == "camelot" and -2 or 1, env.client.game == "camelot" and 1 or 0)
            frame:SetScript("OnClick", function() env.HideUIPanel(parent) end)
        end
        return frame
    end
    env.CreateFrame = newFrame
    env.Minimap = newFrame("Frame", "Minimap")
    env.securecallfunction = function(fn, ...) return fn(...) end
    env.strmatch = string.match
    env.IsControlKeyDown = function() return env.controlDown or false end
    env.GetCursorPosition = function() return 150, 125 end
    env.UIParent = newFrame("Frame", "UIParent")
    env.GameTooltip = newFrame("GameTooltip", "GameTooltip")
    for _, name in ipairs({ "LootFrame", "MerchantFrame", "QuestFrame", "QuestFrameRewardPanel",
        "QuestFrameDetailPanel", "QuestInfoFrame", "GroupLootContainer", "GroupLootFrame1", "MailFrame", "OpenMailFrame" }) do
        newFrame("Frame", name):Hide()
    end
    if env.client.scrollBoxLoot then
        env.LootFrame.ScrollBox = newFrame("Frame")
        newFrame("Frame", "ContainerFrameCombinedBags"):Hide()
    else
        for i = 1, 4 do
            local button = newFrame("Button", "LootButton" .. i)
            button.slot = i
        end
    end
    env.NUM_CONTAINER_FRAMES = env.client.scrollBoxLoot and 7 or 13
    for i = 1, env.NUM_CONTAINER_FRAMES do newFrame("Frame", "ContainerFrame" .. i):Hide() end
    env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) table.insert(env.messages, text) end }
    env.UnitNameUnmodified = function() return options.name or "Character", "Surname" end
    env.UnitClass = function() return "Warrior", "WARRIOR" end
    env.UnitRace = function() return "Human", "Human" end
    env.UnitFactionGroup = function() return "Alliance" end
    env.GetRealmName = function() return "Realm" end
    env.GetCurrentRegion = function() return 3 end
    env.Enum = { LootSlotType = { None = 0, Item = 1, Money = 2, Currency = 3 } }
    if env.client.scrollBoxLoot then
        env.GetCurrentRegionName = function() return "EU" end
        env.RegionalUniqueNamesEnabled = function() return true end
        env.Enum.GameRule = { RPRuleset = 1, PvPRuleset = 2, HardcoreRuleset = 3 }
        env.Enum.BagIndex = { ReagentBag = 5 }
        env.C_GameRules = { IsGameRuleActive = function() return false end }
    end
    env.strlenutf8 = function(value)
        local _, count = value:gsub("[^\128-\193]", "")
        return count
    end
    env.GetLocale = function() return options.locale or "enUS" end
    env.GetBuildInfo = function() return "test", "test", "test", env.client.interface end
    env.GetTime = function() return env.time end
    env.C_Timer = { After = function(_, callback) table.insert(env.timers, callback) end }
    function env.runTimers()
        local timers = env.timers
        env.timers = {}
        env.time = env.time + 0.01
        for _, callback in ipairs(timers) do callback() end
    end
    env.UnitAffectingCombat = function() return env.inCombat or false end
    env.IsBagOpen = function(bag) return env.openBags[bag] or false end
    env.GetMoneyString = function(amount) return tostring(amount) .. "c" end
    env.HideUIPanel = function(frame) frame:Hide() end
    env.C_AddOns = { GetAddOnMetadata = function(name, key)
        assert(name == env.addonName and key == "Version")
        return options.version or "@project-version@"
    end }
    env.C_Item = {
        GetItemInfo = function(id)
            local item = env.items[id]
            if not item or item.pending then return nil end
            return item.name, item.link, item.quality, 1, 1, "Misc", "Junk", item.maxStackSize or 20, "", 134400, item.price
        end,
        GetItemIconByID = function() return 134400 end,
        GetItemQualityColor = function() return 1, 1, 1, "ffffff" end,
        IsBound = function(location)
            return env.bags[location.bag].slots[location.slot].boundFallback or false
        end,
    }
    -- Mirrors C_EquipmentSet and EquipmentManager_GetLocationData where the Equipment Manager loads.
    env.equipmentSets = {}
    if env.client.equipmentSets then
        env.C_EquipmentSet = {
            GetEquipmentSetIDs = function()
                local ids = {}
                for id in pairs(env.equipmentSets) do table.insert(ids, id) end
                return ids
            end,
            GetItemLocations = function(id) return env.equipmentSets[id] end,
        }
        env.EquipmentManager_GetLocationData = function(location)
            return type(location) == "table" and location or {}
        end
    end
    function env.addSetItem(setID, bag, slot)
        env.equipmentSets[setID] = env.equipmentSets[setID] or {}
        table.insert(env.equipmentSets[setID], { isPlayer = true, isBags = true, bag = bag, slot = slot })
    end
    env.ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return { bag = bag, slot = slot } end }
    env.C_Container = {
        GetContainerNumSlots = function(bag) return env.bags[bag] and env.bags[bag].size or 0 end,
        GetContainerItemInfo = function(bag, slot) return env.bags[bag] and env.bags[bag].slots[slot] end,
        GetContainerItemQuestInfo = function(bag, slot)
            local item = env.C_Container.GetContainerItemInfo(bag, slot)
            return item and item.quest or { isQuestItem = false }
        end,
        GetContainerNumFreeSlots = function(bag)
            local data = env.bags[bag]
            if not data then return 0, 0 end
            local count = data.size
            for _ in pairs(data.slots) do count = count - 1 end
            return count, data.family or 0
        end,
        PickupContainerItem = function(bag, slot)
            if env.pickupFails then return end
            local item = env.bags[bag].slots[slot]
            env.cursor = { "item", env.wrongCursorID or item.itemID }
            env.pickedUp = { bag, slot, item }
            env.bags[bag].slots[slot] = nil
        end,
        UseContainerItem = function(bag, slot) table.insert(env.sold, { bag, slot }) end,
    }
    env.GetCursorInfo = function() if env.cursor then return unpack(env.cursor) end end
    env.ClearCursor = function()
        if env.pickedUp then
            local p = env.pickedUp
            env.bags[p[1]].slots[p[2]] = p[3]
        end
        env.cursor, env.pickedUp = nil, nil
    end
    env.DeleteCursorItem = function()
        if env.deleteFails then return end
        table.insert(env.deleted, env.cursor[2])
        env.cursor, env.pickedUp = nil, nil
    end
    env.StaticPopup_Hide = function(key)
        if env.popup and env.popup.key == key then env.popup = nil end
    end
    env.StaticPopup_Show = function(key, text1, text2, data)
        env.popup = { key = key, text1 = text1, text2 = text2, data = data }
    end
    env.Settings = {
        RegisterCanvasLayoutCategory = function(frame, name)
            env.category = { GetID = function() return 42 end, name = name, frame = frame }
            return env.category
        end,
        RegisterAddOnCategory = function(category) env.registeredCategory = category end,
        OpenToCategory = function(id) env.openedCategory = id end,
    }
    env.EventRegistry = { RegisterCallback = function(_, event, fn, owner)
        env.callbacks[event] = function(...) fn(owner, ...) end
    end }
    env.hooksecurefunc = function(name, fn)
        assert(name == "QuestInfoItem_OnClick")
        env.hooks[name] = fn
    end
    env.GetNumLootItems = function() return #env.loot end
    env.LootSlotHasItem = function(slot) return env.loot[slot] ~= nil end
    env.GetLootSlotType = function(slot) return env.loot[slot].kind or 1 end
    env.GetLootSlotLink = function(slot) return env.loot[slot].link end
    env.GetLootSlotInfo = function(slot)
        local item = env.loot[slot]
        return 134400, item.name, item.quantity or 1, nil, item.quality or 0, false, item.quest
    end
    env.LootSlot = function(slot) table.insert(env.looted, slot) end
    env.GetNumQuestChoices = function() return #(env.choices or {}) end
    env.GetNumQuestRewards = function() return #(env.rewards or {}) end
    env.GetNumQuestItems = function() return 0 end
    env.GetQuestItemInfo = function(kind, i)
        local item = (kind == "choice" and env.choices or env.rewards)[i]
        return item.name, 134400, item.quantity or 1, item.quality or 1, true, item.itemID
    end
    env.GetQuestItemLink = function(kind, i)
        return (kind == "choice" and env.choices or env.rewards)[i].link
    end

    function env.addItem(id, price, overrides)
        local name = overrides and overrides.name or "Item " .. id
        local item = { name = name, quality = 0, price = price,
            link = "|cffaaaaaa|Hitem:" .. id .. ":0|h[" .. name .. "]|h|r" }
        for key, value in pairs(overrides or {}) do item[key] = value end
        env.items[id] = item
        return item
    end
    function env.putItem(bag, slot, id, overrides)
        env.bags[bag] = env.bags[bag] or { size = 8, slots = {} }
        local item = env.items[id] or env.addItem(id, 1)
        local entry = { itemID = id, hyperlink = item.link, stackCount = 1,
            quality = item.quality, isLocked = false, isBound = false }
        for key, value in pairs(overrides or {}) do entry[key] = value end
        env.bags[bag].slots[slot] = entry
        return entry
    end
    function env.fire(event, ...)
        if env.DCIFrame.events[event] then env.DCIFrame:Fire("OnEvent", event, ...) end
    end
    -- The client sends BAG_UPDATE per changed bag, then BAG_UPDATE_DELAYED once.
    function env.updateBags(...)
        for i = 1, select("#", ...) do env.fire("BAG_UPDATE", (select(i, ...))) end
        env.fire("BAG_UPDATE_DELAYED")
    end
    function env.acceptPopup()
        env.StaticPopupDialogs[env.popup.key].OnAccept({}, env.popup.data)
    end
    if options.beforeLoad then options.beforeLoad(env) end
    for line in Helpers.readFile("DeleteCheapestItem.toc"):gmatch("[^\r\n]+") do
        if line:match("%.lua$") then
            local chunk = assert(loadfile(line))
            setfenv(chunk, env)(env.addonName, env.addon)
        end
    end
    if options.initialize ~= false then env.fire("ADDON_LOADED", env.addonName) end
    return env
end

return Helpers
