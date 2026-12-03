-- A broker display (Titan Panel, ChocolateBar, ...) brings LibDataBroker: Charades shows in it as a
-- launcher, through the display's library, with the minimap button's clicks and tooltip

check("broker: nothing without a display", LibStub == nil)
local objects, created = {}, 0
LibStub = function(name, silent)
  if name == "LibDataBroker-1.1" then
    return { NewDataObject = function(_, objectName, object) created = created + 1; objects[objectName] = object; return object end }
  end
  assert(silent, "LibStub: no " .. name)
end
-- the display loads after Charades
loader.scripts.OnEvent(loader, "ADDON_LOADED", "SomeBrokerDisplay")
local launcher = objects.Charades
check("broker: a launcher once a display has loaded", launcher ~= nil and launcher.type == "launcher" and launcher.icon == ns.ICON
  and launcher.label == "Charades")
loader.scripts.OnEvent(loader, "ADDON_LOADED", "AnotherAddon")
check("broker: only once", created == 1)
local displayButton = CreateFrame("Button", "SomeBrokerButton", UIParent)
ns.CloseMinimapMenu()
launcher.OnClick(displayButton, "LeftButton")
check("broker: left-click opens the quick menu", CharadesMinimapMenu.shown)
local panelShown = ns.panel:IsShown()
launcher.OnClick(displayButton, "RightButton")
check("broker: right-click opens the window and closes the quick menu", ns.panel:IsShown() ~= panelShown and not CharadesMinimapMenu.shown)
launcher.OnClick(displayButton, "RightButton")
local lines = {}
launcher.OnTooltipShow({ AddLine = function(_, text) lines[#lines + 1] = text end })
check("broker: the tooltip as the minimap button's", lines[1] == "Charades" and #lines == 3 and lines[2]:find("Left-click", 1, true) ~= nil)
LibStub = nil
