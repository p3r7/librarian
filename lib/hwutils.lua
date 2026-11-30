-- librarian/hwutils

local hwutils = {}


-- ------------------------------------------------------------------------
-- deps

local binutils   = include('librarian/lib/binutils')
local paramutils = include('librarian/lib/paramutils')
local midiutil = include('librarian/lib/midiutil')
local nbutils = include('librarian/lib/nbutils')


-- ------------------------------------------------------------------------
-- constructors

function hwutils.hw_from_static(t, MOD_STATE, id, count, midi_device, ch, nb)
  -- reveiw: copy table?
  local hw = t

  hw.MOD_STATE = MOD_STATE

  if not hw.display_name then
    hw.display_name = hw.kind
  end

  if not hw.shorthand then
    hw.shorthand = hw.kind
  end

  if not hw.ch then
    hw.ch = 1
  end

  -- had default hw device name, typically USB midi devices
  if hw.midi_device and midi_device == midiutil.MIDI_DEV_ALL then
    -- pass
  else
    hw.midi_device = midi_device
  end

  hw.id = id
  hw.fqid = hw.shorthand.."_"..id
  if count > 1 then
    hw.display_name = hw.display_name.." #"..id
  end

  if hw.plays_notes then
    hw.nb = true
    if nb ~= nil and not nb then
      hw.nb = false
    end
  end

  hw.param_props = {}
  hw.param_list = {}
  for _, p in pairs(hw.params) do
    hw.param_props[p.name] = p
    table.insert(hw.param_list, p.name)
  end

  function hw:get_nb_params()
    local count = #self.params
    if self.pgm_count or self.pgm_list then
      count = count + 1
    end
    return count
  end

  function hw:register_params()
    local supports_pgm_change = false
    if self.pgm_list then
      params:add_option(self.fqid .. '_pgm', "Program", self.pgm_list)
      supports_pgm_change = true
    elseif self.pgm_count then
      params:add{ type = "number", id = self.fqid .. '_pgm', name = "Program",
                  min = 1, max = self.pgm_count }
      supports_pgm_change = true
    end
    if supports_pgm_change then
      params:set_action(self.fqid .. '_pgm',
                        function(pgm_id)
                          -- NB: lua 1-based, midi (& device sysex dumps in general) is 0-based
                          midiutil.send_pgm_change(self.midi_device, self.ch, pgm_id - 1)
                          self.pgm = pgm_id
      end)
    end

    paramutils.add_params(hw, self.param_props, self.param_list)
  end

  function hw:register_nb_players()
    nbutils.register_player(self)
  end

  return hw
end


-- ------------------------------------------------------------------------
-- helpers

-- NB: the clone falls back to its parent for anything not set on it
-- (methods, `midi_device`, `supports_*`, `default_fmt`, param maps registered later...)
--
-- REVIEW: param maps (`cc_param_map`...) are still the parent's, keyed by cc/nrpn only
-- indeed, case of a device that listens to several channel, w/ same CC numbers...
function hwutils.cloned(hw)
  local clone = {
    parent = hw,
    child_hw = {},

    id = hw.id,
    fqid = hw.fqid,
    ch = hw.ch,
  }
  return setmetatable(clone, {__index = hw})
end

function hwutils.og(hw)
  local og = hw
  while og.parent do
    og = og.parent
  end
  return og
end


-- ------------------------------------------------------------------------
-- hw params lookup maps

function hwutils.hw_cc_map(hw_list)
  local m = {}
  for _, hw in ipairs(hw_list) do
    m[hw.fqid] = hw.cc_param_map
  end
  return m
end

function hwutils.hw_cc14_map(hw_list)
  local m = {}
  for _, hw in ipairs(hw_list) do
    m[hw.fqid] = hw.cc14_param_map
  end
  return m
end

-- ch -> cc14 -> hw[]
function hwutils.cc14_hw_map(hw_list)
  local m = {}
  for _, hw in ipairs(hw_list) do
    if hw.cc14_param_map then
      for ch, ch_map in pairs(hw.cc14_param_map) do
        m[ch] = m[ch] or {}
        for cc14, _entry in pairs(ch_map) do
          m[ch][cc14] = m[ch][cc14] or {}
          table.insert(m[ch][cc14], hw)
        end
      end
    end
  end
  return m
end

function hwutils.hw_rpn_map(hw_list)
  local m = {}
  for _, hw in ipairs(hw_list) do
    m[hw.fqid] = hw.rpn_param_map
  end
  return m
end

function hwutils.hw_nrpn_map(hw_list)
  local m = {}
  for _, hw in ipairs(hw_list) do
    m[hw.fqid] = hw.nrpn_param_map
  end
  return m
end


-- ------------------------------------------------------------------------
-- hw params lookup fns

local IGNORED_MIDI_DEVS = {
  "16n", "bleached", "h2o2d",
}

function hwutils.hw_matched_dev(hw, dev)
  return ( hw.midi_device == dev.name
           or ( hw.midi_device == midiutil.MIDI_DEV_ALL
                and not tab.contains(IGNORED_MIDI_DEVS, dev.name) ) )
end

-- NB: `hw_rpn_map` / `hw_nrpn_map` are `fqid -> ch -> id` maps (see `paramutils.add_param`)

local function should_parse_ch_map(dev, ch, hw_map, hw_ch_map)
  if hw_ch_map == nil then
    return false
  end
  for hw_fqid, ch_map in pairs(hw_ch_map) do
    local hw = hw_map[hw_fqid]
    if ch_map[ch] ~= nil
      and hwutils.hw_matched_dev(hw, dev) then
      return true
    end
  end
  return false
end

local function listens_for_ch_map(hw, ch, hw_ch_map)
  if hw_ch_map == nil then
    return false
  end
  local ch_map = hw_ch_map[hw.fqid]
  return ( ch_map ~= nil and ch_map[ch] ~= nil )
end

function hwutils.should_parse_rpn(dev, ch, hw_map, hw_rpn_map)
  return should_parse_ch_map(dev, ch, hw_map, hw_rpn_map)
    end

function hwutils.listens_for_rpn(hw, ch, hw_rpn_map)
  return listens_for_ch_map(hw, ch, hw_rpn_map)
end

function hwutils.should_parse_nrpn(dev, ch, hw_map, hw_nrpn_map)
  return should_parse_ch_map(dev, ch, hw_map, hw_nrpn_map)
end

function hwutils.listens_for_nrpn(hw, ch, hw_nrpn_map)
  return listens_for_ch_map(hw, ch, hw_nrpn_map)
end

-- function hwutils.should_parse_as_cc14(dev, ch, cc, hw)
--   for cc14, _param in pairs(hw.cc14_param_map) do
--     local id = binutils.ensure_14bits_as_table(cc14)
--     if hw.ch == ch
--       and hwutils.hw_matched_dev(hw, dev)
--       and tab.contains(id, cc) then
--       return true
--     end
--   end
-- end


-- ------------------------------------------------------------------------

return hwutils
