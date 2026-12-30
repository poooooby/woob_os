-- The Radio app's model on HeartGold / SoulSilver: the Pokegear's Radio Card, played by the engine's own shows through a
-- stand-in for the Pokegear (no screen of its own). The stations heard here and now, their words line by line, the songs
-- they start -- which go on in the field, as the Pokegear leaves them -- are all the game's. Its dial is a disc with a
-- station here and there; ours is a band, so each station has a place on it (src/gb/radio.lua's interface: its header).
--
--   Rd = radio(host, Gd)

local KNOB_MAX, STEP, HIST = 80, 1 / 30, 12
-- (a station by its first show: its place on the band. One heard all over the dial has the middle)
local KNOBS = { music = 12, talk = 28, profiles = 44, party = 60, flute = 76, unown = 40, signal = 40, rocket = 40 }
-- (a show's look in the window)
local LOOK = { music = "POKEMON_MUSIC", talk = "OAKS_POKEMON_TALK", profiles = "TRAINER_PROFILES", town = "PLACES_AND_PEOPLE",
               party = "LETS_ALL_SING", drama = "POKEMON_DRAMA", password = "BUENAS_PASSWORD", flute = "POKE_FLUTE_RADIO",
               rocket = "ROCKET_RADIO", unown = "UNOWN_RADIO", signal = "EVOLUTION_RADIO" }

return function(H, Gd)
  local engine = H.engine
  local Rd = { KNOB_MAX = KNOB_MAX, version = 0, histVersion = 0 }
  local radio, list, knob, acc, last = nil, {}, 40, 0, nil
  local hist, histN, l1, l2, station, feat, featShow = {}, 0, nil, nil, nil, nil, nil
  local cur = { look = nil, name = nil }

  function Rd.available(s) return s ~= nil and s.gear == true and s.radioCard == true end

  local function clearHist()
    for i = 1, histN do hist[i] = nil end
    histN, l1, l2 = 0, nil, nil
    Rd.histVersion = Rd.histVersion + 1
  end
  local function addLine(s)
    s = s and s:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if s == "" then return end
    for i = math.min(histN + 1, HIST), 2, -1 do hist[i] = hist[i - 1] end
    hist[1] = s
    histN = math.min(histN + 1, HIST)
    Rd.histVersion = Rd.histVersion + 1
  end
  -- (a station's strength: how far the band's needle is from it)
  local function wide(s) return s[3] >= 50 end
  local function stationAt(k)
    for _, r in ipairs(list) do
      if r.wide then return r, true end
      if math.abs(r.knob - k) <= 4 then return r, math.abs(r.knob - k) <= 1 end
    end
  end
  -- (the show on now, as the engine chooses it)
  local function showOf(s) return s[4][os.date("*t").hour % #s[4] + 1] end
  local names = {}
  local function nameOf(show)
    local got = names[show]
    if got == nil then
      local R = engine("src.core.game4.Radio")
      local row = R and R.shows and R.shows[show]
      got = row and Gd.title(Gd.text(row.bank, 0) or "") or false
      names[show] = got
    end
    return got or nil
  end
  local function heard()
    if not radio then return end
    if radio.station ~= station then
      station = radio.station
      clearHist()
    end
    if radio.show ~= featShow then featShow, feat = radio.show, nil end
    local a, b = radio.lines[1], radio.lines[2]
    if b ~= l2 or a ~= l1 then
      -- (a line that only moved up was heard before)
      if a and a ~= l1 and a ~= l2 then addLine(a) end
      if b and b ~= l2 then addLine(b) end
      l1, l2 = a, b
      Rd.version = Rd.version + 1
    end
    local show = station and showOf(station) or nil
    cur.look, cur.name = show and LOOK[show] or nil, show and nameOf(show) or nil
  end

  -- (where the engine's needle stands for a place on the band: on the station, a little off it, or on nothing)
  local function tune()
    local r, strong = stationAt(knob)
    if r and r.wide then radio.x, radio.y = 128 + math.floor((knob - KNOB_MAX / 2) * 1.25), 92
    elseif r then radio.x, radio.y = r.x, r.y - (strong and 0 or 6)
    else radio.x, radio.y = 128, 142 end
    radio:start()
    acc = 0
    heard()
  end

  function Rd.open()
    Rd.close()
    local R, Dialogue, g, s = engine("src.core.game4.Radio"), engine("src.core.game4.Dialogue"), H.game(), H.session()
    local cart = Gd.cart()
    if not (R and Dialogue and g and s and cart and s.radioCard) then return false end
    local words = Dialogue.new(cart)
    -- (the Pokemon a show names is the one it's on about)
    local text = { message = function(_, bank, id, ...)
      if bank == 237 then feat = id end
      return words:message(bank, id, ...)
    end }
    radio = Gd.call(R.new, { player = s, cart = cart, text = text, font = g.font, audio = g.audio, game = g })
    if not radio then return false end
    radio:enter()
    names, list = {}, {}
    for _, st in ipairs(radio.stations) do
      local show = showOf(st)
      local k = KNOBS[st[4][1]] or 40
      list[#list + 1] = { knob = k, frequency = ("%.1f"):format((k + 2) / 4), station = LOOK[show], name = nameOf(show),
                          x = st[1], y = st[2], wide = wide(st) }
    end
    -- (the needle where the Pokegear left it)
    local x, y = radio.x, radio.y
    knob = 36
    for _, r in ipairs(list) do
      local st = radio.stations[_]
      if r.wide then knob = math.max(0, math.min(KNOB_MAX, math.floor(((x - 128) / 1.25 + KNOB_MAX / 2) / 2 + 0.5) * 2))
      elseif (x - st[1]) ^ 2 + (y - st[2]) ^ 2 <= st[3] * st[3] then knob = r.knob break end
    end
    tune()
    return true
  end
  -- (a wall radio plays by itself here, in the field)
  function Rd.openStation() return Rd.open() end
  function Rd.close()
    if radio then pcall(radio.leave, radio) end
    radio, list, last, acc, station, feat, featShow = nil, {}, nil, 0, nil, nil, nil
    cur.look, cur.name = nil, nil
    clearHist()
  end
  function Rd.isOpen() return radio ~= nil end
  function Rd.fixed() return nil end

  function Rd.step(clock)
    if not radio then return end
    if last == nil then last = clock end
    acc = math.min(1, acc + math.max(0, clock - last))
    last = clock
    while acc >= STEP do
      acc = acc - STEP
      local ok, err = pcall(radio.update, radio, STEP)
      if not ok then
        if H.log then H.log("the radio stopped: %s", tostring(err)) end
        return Rd.close()
      end
      heard()
    end
  end

  function Rd.knob() return knob end
  function Rd.setKnob(k)
    if not radio then return false end
    k = math.max(0, math.min(KNOB_MAX, math.floor((tonumber(k) or 0) / 2 + 0.5) * 2))
    if k == knob then return false end
    knob = k
    tune()
    return true
  end
  function Rd.stations() return list end
  function Rd.current() return cur.look, cur.name, "" end
  function Rd.lines() return radio and radio.lines[1] or "", radio and radio.lines[2] or "" end
  function Rd.history(i) return hist[i] end
  function Rd.historyCount() return histN end
  function Rd.featured() return radio and radio.show == "talk" and feat or nil end
  function Rd.lucky() return nil end
  function Rd.song() return nil end
  function Rd.playing() return station ~= nil and radio ~= nil and radio.idle ~= true end
  return Rd
end
