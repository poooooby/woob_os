-- The trainer card, modern, on Black / White (src/apps/trainercard.lua the window), over src/gen4/trainercard.lua's
-- pictures' cutter: the field menu's card and the Ready list's (TrainerCard.open, which waits in the game's event) open
-- ours, and closing it is back there. What it says is the game's own: its rank (CardData.rank, 0 to 5), its records, the
-- Pokedex as ours counts it, Unova's Badges. The portrait and the Badges are the cart's. The game's own card, with its
-- phrase, its signature and the Badges to polish, is a button of the window (card.classic).
--
--   deps, besides Gen 4's: ask (menus.lua's Mn.ask), pixels (pixels.lua's), fade(game)
return function(under)
  return function(H, Gd, deps)
    local floor, min, max = math.floor, math.min, math.max
    local Gt = under(H, Gd, deps)
    local engine, call, T = H.engine, Gd.call, deps.T
    local PATH, ART = "src.core.game5.menu.TrainerCard", "a/0/4/0"
    local PALETTES = { white = { 15, 16, 17, 18, 19, 20 }, black = { 5, 6, 7, 8, 9, 10 } }
    local BADGES = {
      { "Trio", "Cilan", { 150, 214, 130 } }, { "Basic", "Lenora", { 196, 170, 220 } },
      { "Insect", "Burgh", { 176, 206, 90 } }, { "Bolt", "Elesa", { 255, 214, 70 } },
      { "Quake", "Clay", { 206, 158, 104 } }, { "Jet", "Skyla", { 140, 196, 255 } },
      { "Freeze", "Brycen", { 150, 226, 250 } }, { "Legend", "Drayden", { 170, 140, 236 } },
    }
    -- (Striaton's leader is the one whose type beats the first partner's)
    local TRIO = { [495] = "Chili", [498] = "Cress", [501] = "Cilan" }
    local function num(v) return floor(tonumber(v) or 0) end
    local grouped = Gt.grouped
    local Px = deps.pixels and deps.pixels(H)

    local function portrait(g, rank)
      local girl, pal = g.player.gender == "girl", PALETTES[g.version] or PALETTES.black
      return Gt.cut((girl and "f" or "m") .. rank, 256, 192, function(LG)
        LG.draw(Px.screen(g.cart, ART, 31, girl and 44 or 43, pal[min(5, rank) + 1], 256, 192))
      end)
    end
    -- (at rest, as clean as it was given: the last cells are the dull ones)
    local function badge(i)
      return Gt.cut(i, 128, 128, function() Px.cell(Gd.cart(), ART, 27, 45, i - 1, 2, 64, 64) end)
    end

    function Gt.pictures(_, rank)
      local g, trainer, badges = H.game(), nil, {}
      return {
        portrait = function(cx, foot, w, h)
          if trainer == nil then trainer = portrait(g, rank) or false end
          local K, pic = deps.kit, trainer
          if not pic then return false end
          local s = min(w / pic.w, h / pic.h) * K.sc
          if floor(s) >= 1 and floor(s) >= s * 0.85 then s = floor(s) end
          Gt.put(pic, K.X(cx) - pic.w * s / 2, K.Y(foot) - pic.h * s, s)
          return true
        end,
        badge = function(_, i, cx, cy, size, _, have)
          if badges[i] == nil then badges[i] = badge(i) or false end
          local K, pic = deps.kit, badges[i]
          if not pic then return end
          local s = size / max(pic.w, pic.h) * K.sc
          Gt.put(pic, K.X(cx) - pic.w * s / 2, K.Y(cy) - pic.h * s / 2, s, have)
        end,
      }
    end

    function Gt.read(g)
      local p, D = g and g.player, engine("src.core.game5.CardData")
      if not (p and D) then return nil end
      local rank, r, time = num(call(D.rank, g)), call(D.records, p) or {}, num(p.playtime)
      local card = { name = tostring(p.name or ""), female = p.gender == "girl", idText = string.format("%05d", num(p.trainerId) % 65536),
                     money = Gd.money(p), hours = min(999, floor(time / 3600)), minutes = floor(time / 60) % 60,
                     region = T("tc.region.unova"), stars = rank, maxStars = 5, tier = min(4, rank), sets = {}, records = {}, party = {} }
      if deps.dex and (tonumber(p.stage) or 0) >= 4 then
        local book = call(deps.dex.open, p)
        local mode = book and book.modes and book.modes[#book.modes]
        local n = mode and book.counts and book.counts[mode]
        if n then card.dex = { caught = num(n.caught), seen = num(n.seen), total = book.lists[mode] and #book.lists[mode] or 0 } end
      end
      local set, got = { title = T("tc.badges.unova"), badges = {} }, 0
      for i, def in ipairs(BADGES) do
        local have = p.badges ~= nil and p.badges[i] == true
        if have then got = got + 1 end
        set.badges[i] = { name = def[1], leader = i == 1 and TRIO[p.starter] or i == 8 and g.version == "white" and "Iris" or def[2],
                          have = have, color = def[3] }
      end
      card.sets[1] = set
      local recs = card.records
      local function add(icon, color, label, value, sub)
        recs[#recs + 1] = { icon = icon, color = color, label = T(label), value = value, sub = sub }
      end
      local debut = call(D.debut, p)
      if type(debut) == "table" and debut.year then
        local halls = p.services and p.services.postgame and p.services.postgame.hallOfFame
        card.champion = type(halls) == "table" and #halls > 0 and T.f("tc.championTimes", tostring(#halls)) or T("tc.rec.debut")
        add("medal", { 255, 184, 40 }, "tc.rec.debut", string.format("%04d-%02d-%02d", num(debut.year), num(debut.month), num(debut.day)))
      end
      add("check", { 255, 149, 0 }, "tc.rec.badges", string.format("%d / 8", got))
      if num(r.battles) > 0 then add("network", { 10, 132, 255 }, "tc.rec.link", grouped(r.battles), T.f("tc.winLoss", grouped(r.wins), grouped(r.losses))) end
      if num(r.trades) > 0 then add("internet", { 90, 200, 250 }, "tc.rec.trades", grouped(r.trades)) end
      if card.dex then
        add("pokeball", { 236, 64, 72 }, "tc.rec.owned", grouped(card.dex.caught))
        add("eye", { 90, 200, 250 }, "tc.rec.seen", grouped(card.dex.seen))
      end
      local fought = num(r.wild) + num(r.trainers)
      if fought > 0 then add("flame", { 255, 96, 60 }, "tc.rec.battles", grouped(fought)) end
      for i, mon in ipairs(p.party or {}) do
        if i <= 6 and not Gd.isEgg(mon) then
          card.party[#card.party + 1] = { sp = mon.id + Gd.FORM * num(mon.form), level = tonumber(mon.level), mon = mon }
        end
      end
      card.art = Gt.pictures(p, rank)
      return card
    end

    function Gt.ready() return deps.on() == true end
    function Gt.install()
      deps.wrap(PATH, "open", function(g)
        if deps.on() ~= true or g ~= H.game() or not g.script then return nil end
        local card = Gt.read(g)
        if not card then return nil end
        local classic = false
        card.classic = function() classic = true end
        local shown = deps.ask(g, {}, function(done)
          return deps.Sh.openFull("trainercard", g.player, done, nil, { menu = card, chrome = false, noHints = true, grow = true })
        end)
        if classic and deps.fade then deps.fade(g) end
        return shown and not classic and true or nil
      end)
    end
    return Gt
  end
end
