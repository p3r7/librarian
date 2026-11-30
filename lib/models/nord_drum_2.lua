-- librarian/model/nord drum 2
--
-- NB: requires the device to have been updated to v3.0
--
-- manual: https://www.nordkeyboards.com/sites/default/files/files/downloads/manuals/nord-drum-2/Nord%20Drum%202%20English%20User%20Manual%20v3.0x%20Edition%20F.pdf
-- banks: https://www.nordkeyboards.com/sound-libraries/product-libraries/drums/nord-drum-2/nord-drum-2-factory-sounds


local NordDrum2 = {}
local GenericHw = include('librarian/lib/hw')
setmetatable(NordDrum2, {__index = GenericHw})

local KIND = "nord_drum_2"
local SHORTHAND = "nd2"
local DISPLAY_NAME = "Nord Drum 2"


-- ------------------------------------------------------------------------
-- deps

local controlspec = require "controlspec"
local formatters = require "formatters"
local voice = require 'lib/voice'

local inspect = include("librarian/lib/inspect")
local binutils = include('librarian/lib/binutils')
local hwutils = include('librarian/lib/hwutils')
local midiutil = include('librarian/lib/midiutil')
local paramutils = include('librarian/lib/paramutils')
local nbutils = include('librarian/lib/nbutils')

local nd2 = include('librarian/lib/models/impl/nord_drum_2/nord_drum_2')
local nd2_fmt = include('librarian/lib/models/impl/nord_drum_2/fmt')
local nd2_sysex = include('librarian/lib/models/impl/nord_drum_2/sysex')

include('librarian/lib/core')


-- ------------------------------------------------------------------------
-- consts

local DO_EXPOSE_EDIT_ALL_VOICE_PARAMS = false


-- ------------------------------------------------------------------------
-- API - exposed object params

NordDrum2.PARAMS = {
  'voice_channels',
  'global_channel_notes',
}

local VOICE_CH_LIST = {1, 2, 3, 4, 5, 6}

local GLOBAL_CH = 10
local GLOBAL_CH_NOTES = {60, 62, 64, 65, 67, 69}


-- ------------------------------------------------------------------------
-- API - constructors

function NordDrum2.new(MOD_STATE, id, count, midi_device, ch, nb)
  ch = ch or GLOBAL_CH

  local hw = GenericHw.new(
    {
      kind         = KIND,
      shorthand    = SHORTHAND,
      display_name = DISPLAY_NAME,
      plays_notes  = true,
    },
    MOD_STATE, id, count, midi_device, ch, nb)
  setmetatable(hw, {__index = NordDrum2})

  hw.global_channel_notes = GLOBAL_CH_NOTES
  hw.voice_channels       = VOICE_CH_LIST

  hw.default_fmt = nd2_fmt.format_basic

  hw.supports_all_notes_off = false
  hw.supports_notes_off = false

  -- NB: voice currently active for edit on the device (1-based), unknown until the first focus CC is received
  hw.active_voice = 1
  hw.rcv_cc14_msb = {}

  -- NB: `child_hw[v]` is the sub-hw for voice `v`
  for v=1,nd2.NB_VOICES do
    hw:add_child('v'..v, hw.voice_channels[v])
  end

  return hw
end


-- ------------------------------------------------------------------------
-- API - conf params

function NordDrum2:set_hw_param(k, v)
  if k == 'voice_channels' then
    if type(v) ~= 'table' or #v ~= nd2.NB_VOICES then
      return false, "expected a list of " .. nd2.NB_VOICES .. " midi channels"
    end
    for i=1,nd2.NB_VOICES do
      if not GenericHw.is_valid_ch(v[i]) then
        return false, "invalid midi channel at index " .. i .. " (expected an int in 1-16)"
      end
    end

    self.voice_channels = {table.unpack(v)}
    for i=1,nd2.NB_VOICES do
      self.child_hw[i].ch = self.voice_channels[i]
    end
    return true
  end

  return GenericHw.set_hw_param(self, k, v)
end


-- ------------------------------------------------------------------------
-- API - norns-assignable params

function NordDrum2:get_nb_params()
  -- NB: in reality we have 2 `nd2.GLOBAL_PARAMS` for selecting the BANK & the PGM
  -- ...but we expose them as a single param for convenience
  local nb_global_params = 1

  local nb_voices = nd2.NB_VOICES
  if DO_EXPOSE_EDIT_ALL_VOICE_PARAMS then
    nb_voices = nb_voices + 1
  end

  -- NB: `+ 1` is for the separators
  local nb_voice_params = (nb_voices * (#nd2.VOICE_PARAMS + 1))

  return nb_global_params + nb_voice_params
end

function NordDrum2:register_params()
  params:add_option(self.fqid .. '_pgm', "Program", nd2.make_pgm_list())
  params:set_action(self.fqid .. '_pgm',
                    function(pgm_id)
                      if self.inhibit_midi then
                        return
                      end
                      local bank, pgm = nd2.pgm_id_to_bank_pgm(pgm_id)
                      self:pgm_change(bank, pgm)
  end)

  for v=1,nd2.NB_VOICES do
    local hw = self.child_hw[v]

    params:add_separator(hw.fqid, "Voice "..v)

    paramutils.add_params(hw, nd2.VOICE_PARAM_PROPS, nd2.VOICE_PARAMS,
                          function(hw, p, _pp, val)
                            self:set_voice_param(v, p, val)
                          end
    )
  end

  if DO_EXPOSE_EDIT_ALL_VOICE_PARAMS then
    params:add_separator(self.fqid..'_v_all', "All Voices ")

    for _, p in pairs(nd2.VOICE_PARAMS) do
      paramutils.add_param(self, nd2.VOICE_PARAM_PROPS, p,
                           function(_hw, p, _pp, val)
                             self:set_param_all_voices(p, val)
                           end
      )
    end
  end

end


-- ------------------------------------------------------------------------
-- implem - norns-assignable params

-- NB: wrapper around `paramutils.set` for multi-voice support
function NordDrum2:set_voice_param(v, p, val)
  if self.inhibit_midi then
    return
  end

  -- NB: the child hw for voice `v` has `ch` set to the voice's channel
  local pp = nd2.VOICE_PARAM_PROPS[p]

  if not pp then
    print("missin param "..p)
    return
  end

  paramutils.set(self.child_hw[v], p, pp, val)

  -- focus to edited channel/voice
  local voice_cc = nd2.GLOBAL_PARAM_PROPS['voice'].cc
  midiutil.send_cc(self.midi_device, self.ch, voice_cc, nd2.VOICE_FOCUS_CC_VALS[v])
  self.active_voice = v
end

function NordDrum2:set_param_all_voices(p, val)
  for v=1,nd2.NB_VOICES do
    local p_id = self.fqid..'_v'..v.."_"..p
    params:set(p_id, val)
  end
end


-- ------------------------------------------------------------------------
-- API - midi

function NordDrum2:pgm_change(bank, program)
  local cc14 = nd2.GLOBAL_PARAM_PROPS['bank'].cc14
  midiutil.send_cc14(self.midi_device, self.ch, cc14, bank-1)
  midiutil.send_pgm_change(self.midi_device, self.ch, program-1)

  -- NB: the nd2 doesn't echo it back, so the mod needs to be told to dump the new pgm
  self.needs_pgm_dump = true
  self.needs_pgm_dump_t = self.MOD_STATE.clock_pgm_dump_t
end


-- ------------------------------------------------------------------------
-- impl - midi rcv

local BANK_CC14 = nd2.GLOBAL_PARAM_PROPS['bank'].cc14
local VOICE_FOCUS_CC = nd2.GLOBAL_PARAM_PROPS['voice'].cc

-- NB: lookups of the voice params by their midi id, used for the edits made from the device itself
-- (those are sent on the global channel, whatever the voice being edited)
local VOICE_CC_TO_PARAM = {}
local VOICE_CC14_MSB_TO_PARAM = {}
local VOICE_CC14_LSB_TO_MSB = {}
for p, pp in pairs(nd2.VOICE_PARAM_PROPS) do
  if pp.cc then
    VOICE_CC_TO_PARAM[pp.cc] = p
  elseif pp.cc14 then
    local id = binutils.ensure_14bits_as_table(pp.cc14)
    VOICE_CC14_MSB_TO_PARAM[id[1]] = p
    VOICE_CC14_LSB_TO_MSB[id[2]] = id[1]
  end
end

function NordDrum2:midi_event(dev, d)
  if d.type == 'sysex' then
    self:handle_sysex(d.raw)
  elseif d.type == 'cc' or d.type == 'cc14' then
    if self.debug then
      print("<- " .. d.type:upper() .. " - " .. self.fqid .. " - ch #" .. d.ch .. " - " .. inspect(d))
    end

    if d.ch == self.ch then
      -- NB: edits made from the device are sent on the global channel,
      -- and apply to the voice currently active for edit
      if not self:handle_global_ch_voice_param(d) then
        self:handle_global_cc(d)
      end
    else
      -- NB: voice params are registered by channel, so we find the voice (and param) from the channel
      local entry = self:param_entry_for_midi(d)
      if entry then
        self:set_param_from_midi(entry, d.val)
      end
    end
  elseif d.type == 'program_change' then
    if d.ch == self.ch then
      self:update_state_from_pgm_change(d.val)
    end
  end
end

-- we ask for the dump of the saved version of the program on each pgm change (see `dump_pgm`)
-- NB: it can differ from what's in memory (unsaved edits), but it's close enough and doesn't need anything from the user
-- the dump of the program in memory can only be trigged on the device (key combo), it's handled too
function NordDrum2:handle_sysex(raw)
  if nd2_sysex.is_pgm_dump(raw) then
    self:pgm_dump_received()
    self:update_state_from_saved_pgm_dump(raw)
  elseif nd2_sysex.is_empty_pgm_dump(raw) then
    self:pgm_dump_received()
    if self.debug then
      print("   empty pgm slot")
    end
  elseif nd2_sysex.is_mem_pgm_dump(raw) then
    self:update_state_from_pgm_dump(raw)
  end
end

-- NB: lets the mod know it can do another dump
function NordDrum2:pgm_dump_received()
  self.last_dump_rcv_t = self.MOD_STATE.clock_pgm_change_t
  self.pgm_dump_on = nil
end

-- NB: called by the mod when the pgm has changed (and the user stopped changing it)
function NordDrum2:dump_pgm()
  local bank, pgm = nd2.pgm_id_to_bank_pgm(params:get(self.fqid .. '_pgm'))
  if self.debug then
    print("-> PGM DUMP - bank " .. bank .. " / pgm " .. pgm)
  end
  nd2_sysex.pgm_dump(self.midi_device, nd2_sysex.DEFAULT_UUID, bank, pgm)
end

function NordDrum2:update_state_from_saved_pgm_dump(raw)
  local bank, pgm = nd2_sysex.pgm_dump_id(raw)
  -- NB: we might have changed pgm since we asked, or this could be a dump we didn't ask for (e.g. a whole bank)
  if nd2.bank_pgm_to_pgm_id(bank, pgm) ~= params:get(self.fqid .. '_pgm') then
    if self.debug then
      print("   ignoring the dump of bank " .. bank .. " / pgm " .. pgm .. ", not the current pgm")
    end
    return
  end

  self:update_state_from_pgm_dump(raw, true)
end

-- NB: `from_saved` if it's the dump of a saved program, as some params are not stored the same way as in memory
function NordDrum2:update_state_from_pgm_dump(raw, from_saved)
  local voices, err = nd2_sysex.parse_pgm_dump(raw)
  if not voices then
    print("   warn - ignoring pgm dump: " .. err)
    return
  end

  if self.debug then
    print("   updating the voice params from a pgm dump")
  end
  self.inhibit_midi = true
  for v, stored in ipairs(voices) do
    local hw = self.child_hw[v]
    if from_saved then
      stored = nd2.saved_to_memory(stored)
    end
    for p, raw_val in pairs(stored) do
      params:set(hw.fqid .. '_' .. p, nd2.norns_value_from_stored(p, raw_val))
    end
  end
  self.inhibit_midi = false
end

function NordDrum2:param_entry_for_midi(d)
  local param_map, id
  if d.type == 'cc' then
    param_map, id = self.cc_param_map, d.cc
  else
    param_map, id = self.cc14_param_map, binutils.ensure_14bits_as_val(d.cc14)
  end
  local ch_map = param_map and param_map[d.ch]
  return ch_map and ch_map[id]
end

function NordDrum2:set_param_from_midi(entry, midi_v)
  local v = midi_v
  if entry.pp.infn then
    v = entry.pp.infn(v)
  end

  if self.debug then
    print("   " .. entry.p_id .. "=" .. v)
  end
  self.inhibit_midi = true
  params:set(entry.p_id, v)
  self.inhibit_midi = false
end

-- returns `true` if `d` was a voice param, routed to the voice active for edit
function NordDrum2:handle_global_ch_voice_param(d)
  local p, val

  if d.type == 'cc14' then
    local msb = binutils.ensure_14bits_as_table(d.cc14)[1]
    p, val = VOICE_CC14_MSB_TO_PARAM[msb], d.val
  elseif VOICE_CC_TO_PARAM[d.cc] then
    p, val = VOICE_CC_TO_PARAM[d.cc], d.val
  elseif VOICE_CC14_MSB_TO_PARAM[d.cc] then
    -- NB: the cc14 is only applied once the LSB is received
    self.rcv_cc14_msb[d.cc] = d.val
    return true
  elseif VOICE_CC14_LSB_TO_MSB[d.cc] then
    local msb = VOICE_CC14_LSB_TO_MSB[d.cc]
    local msb_val = self.rcv_cc14_msb[msb]
    self.rcv_cc14_msb[msb] = nil
    if msb_val ~= nil then
      p, val = VOICE_CC14_MSB_TO_PARAM[msb], (msb_val << 7) + d.val
    else
      return true
    end
  end

  if not p then
    return false
  end

  local hw = self.child_hw[self.active_voice]
  self:set_param_from_midi({
      p = p,
      p_id = hw.fqid .. '_' .. p,
      pp = nd2.VOICE_PARAM_PROPS[p],
      hw = hw,
                           }, val)
  return true
end

-- NB: the bank is not a norns param (it's merged into pgm), and only applies at the next pgm change
-- hence we only keep track of the last received bank select
function NordDrum2:handle_global_cc(d)
  if d.type ~= 'cc' then
    return
  end

  if d.cc == BANK_CC14[1] then
    self.rcv_bank_msb = d.val
  elseif d.cc == BANK_CC14[2] then
    self.rcv_bank = ((self.rcv_bank_msb or 0) << 7) + d.val + 1
  elseif d.cc == VOICE_FOCUS_CC then
    local v = nd2.VOICE_FOCUS_CC_VAL_TO_VOICE[d.val]
    if not v then
      print("   warn - ignoring unknown voice focus value: " .. d.val)
      return
    end
    self.active_voice = v
    if self.debug then
      print("   active voice: " .. v)
    end
  elseif self.debug then
    print("   unknown global CC")
  end
end

function NordDrum2:update_state_from_pgm_change(pgm_0)
  local pgm_p_id = self.fqid .. '_pgm'
  local pgm = pgm_0 + 1
  -- NB: w/o bank select, the bank stays the current one
  local bank = self.rcv_bank or nd2.pgm_id_to_bank_pgm(params:get(pgm_p_id))
  self.rcv_bank_msb = nil
  self.rcv_bank = nil

  if bank < 1 or bank > nd2.NB_BANKS or pgm < 1 or pgm > nd2.NB_PGM_PER_BANK then
    print("   warn - ignoring out of range pgm change: bank "..bank.." / pgm "..pgm)
    return
  end

  self.inhibit_midi = true
  params:set(pgm_p_id, nd2.bank_pgm_to_pgm_id(bank, pgm))
  self.inhibit_midi = false
end


-- ------------------------------------------------------------------------
-- API - nb

function NordDrum2:register_nb_players()
  -- global ch, "hits", trigged w/ `GLOBAL_CH_NOTES` w/ not pitch support
  -- good for drums
  nbutils.register_player(self, "global")

  -- individual voice channels w/ pitch support
  -- good for synth leads
  for v=1,nd2.NB_VOICES do
    local hw = self.child_hw[v]
    print("registering player "..v.." w/ ch="..hw.ch)
    nbutils.register_player(hw, "v"..v)
  end

  -- polyphonic voice abstraction
  NordDrum2.register_poly_player(self)
end

if note_players == nil then
  note_players = {}
end

function NordDrum2.register_poly_player(hw)
  local player = {
    voice_count = nd2.NB_VOICES,
    last_voice = 1,
    release_fn = {},
    alloc_modes = { "rotate", "random" },
    hw = hw,
  }

  local id = "poly"
  local nb_prfx = "nb_" .. hw.fqid
  local player_id = nb_prfx .. "_"..id
  local player_name = hw.display_name .. " "..id
  local allow_mode_p = player_id.."_alloc_mode"

  function player:add_params()
    params:add_group(nb_prfx, nb_prfx, 1)
    params:add_option(allow_mode_p, "alloc mode", self.alloc_modes, 1)
    params:hide(nb_prfx)
  end

  function player:note_on(note, vel)
    local alloc_mode = self.alloc_modes[params:get(allow_mode_p)]
    local next_voice, voice_ch
    if alloc_mode == "rotate" then
      next_voice = self.last_voice % self.voice_count + 1
      self.last_voice = next_voice
      voice_ch = self.hw.voice_channels[next_voice]
    elseif alloc_mode == "random" then
      next_voice = math.random(self.voice_count)
      voice_ch = self.hw.voice_channels[next_voice]
    end
    self.release_fn[note] = function()
      if self.hw.supports_notes_off == false then
        return
      end
      midiutil.send_note_off(self.hw.midi_device, note, 0, voice_ch)
    end
    midiutil.send_note_on(self.hw.midi_device, note, vel*127, voice_ch)
  end

  function player:note_off(note)
    if self.release_fn[note] then
      self.release_fn[note]()
    end
  end

  function player:describe(note)
    return {
      name = player_name,
      supports_bend = false,
      supports_slew = false,
      modulate_description = "unsupported",
    }
  end

  function player:stop_all()
    if self.hw.supports_notes_off == false then
      return
    end
    for _, ch in pairs(self.hw.voice_channels) do
      midiutil.send_all_notes_off(self.hw.midi_device, ch)
    end
  end

  function player:active()
    params:show(nb_prfx)
    _menu.rebuild_params()
  end

  function player:inactive()
    params:hide(nb_prfx)
    _menu.rebuild_params()
  end

  note_players[player_name] = player
end


-- ------------------------------------------------------------------------

return NordDrum2
