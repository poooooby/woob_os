-- The DS games' wiring (src/ds/main.lua) of the new look's page and the Title Menu's default, loaded by the real loader
-- over stand-in games: no cart needed.
--   luajit mods/woob_os/tests/ds_notice_test.lua        (from the gen1recomp root)
package.path = "./?.lua;./?/init.lua;" .. package.path
local T = require("tests.modkit")
local noop = function() end

for _, gen in ipairs({ 4, 5 }) do
  local name = gen == 4 and "HeartGold" or "Black"
  local run = T.sdk.loadMods({ "mods/woob_os" }, { data = {}, generation = gen })
  T.eq(#run.errors, 0, name .. ": loads clean (" .. tostring(run.errors[1]) .. ")")
  local X = run.loader.exports.woob_os._test
  local env = X.env
  local S, No = X.settings or env.settings, env.notice
  T.check(No ~= nil and env.lookPreviews ~= nil, name .. ": the page that asks about the new look, and its previews")
  T.check(X.apps.byId("notice") ~= nil, name .. ": its window")
  S.cache = { read = function() return nil end, write = noop }

  -- (the options a DS game saves: HeartGold's own table ; Black's host's, its `options` being a menu)
  local kept, wrote = {}, 0
  local game = { version = gen == 4 and "heartgold" or "black", mods = run.loader, player = { party = {} }, input = {},
                 writeOptions = function() wrote = wrote + 1 end }
  if gen == 4 then game.options = kept else game.host, game.options = kept, { menu = true } end
  local opts = run.loader.modOptions
  opts.woob_os = opts.woob_os or {}
  local o = opts.woob_os
  local function start(seen)
    S.set("noticesSeen", seen)
    o.titleMenu, wrote = nil, 0
    run.loader.events:emit("game.ready", { game = game })
    return tostring(o.titleMenu) .. "|" .. tostring(env.option("titleMenu"))
  end
  T.eq(start(""), "nil|true", name .. ": Title Menu on, and nothing stored")
  T.eq(No.pending() and No.pending().id, "newLook-1", name .. ": not asked yet")
  T.eq(wrote, 0, name .. ": the options left alone")
  T.eq(start("newLook-1"), "false|false", name .. ": turned down before, off")
  T.check(wrote > 0 and kept.modOptions and kept.modOptions.woob_os.titleMenu == false, name .. ": where the game saves its options")
  T.check(gen == 4 or game.options.modOptions == nil, name .. ": and nowhere else")

  -- (its answers, in the same place)
  start("modernMenus-1")
  local n = No.NOTICES[#No.NOTICES]
  T.eq(No.answer(n, { modernMenus = true, battleUi = true, dialogueBoxes = true, titleMenu = true }, game) > 0, true, name .. ": answered")
  T.check(No.seen("newLook-1") and No.seen("titleMenu-1") and No.pending() == nil, name .. ": once for every game")
  local now = S.get("noticesSeen")
  T.eq(start(now), "nil|true", name .. ": and the title stays on after it")
end
T.finish("woob_os the new look's page on the DS games")
