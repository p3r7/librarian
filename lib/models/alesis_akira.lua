-- librarian/model/alesis akira

local AlesisAkira = {}
local GenericHw = include('librarian/lib/hw')
setmetatable(AlesisAkira, {__index = GenericHw})

AlesisAkira.KIND = "alesis_akira"
AlesisAkira.SHORTHAND = "akr"
AlesisAkira.DISPLAY_NAME = "Alesis Akira"


-- ------------------------------------------------------------------------
-- deps

local controlspec = require "controlspec"
local formatters = require "formatters"
local midiutil = include('librarian/lib/midiutil')
local paramutils = include('librarian/lib/paramutils')

local akira_params = include('librarian/lib/models/impl/alesis_akira/params')

include('librarian/lib/core')


-- ------------------------------------------------------------------------
-- consts

local DEFAULT_CH = 1

AlesisAkira.PARAMS = { 'cc_x', 'cc_y', 'cc_z' }


-- ------------------------------------------------------------------------
-- API - constructors

function AlesisAkira.new(MOD_STATE, id, count, midi_device, ch)
  ch = ch or DEFAULT_CH

  local hw = GenericHw.new(
    {
      kind         = AlesisAkira.KIND,
      shorthand    = AlesisAkira.SHORTHAND,
      display_name = AlesisAkira.DISPLAY_NAME,
      plays_notes  = false,
    },
    MOD_STATE, id, count, midi_device, ch)
  setmetatable(hw, {__index = AlesisAkira})

  hw.cc_x = akira_params.DEFAULT_CCS.X
  hw.cc_y = akira_params.DEFAULT_CCS.Y
  hw.cc_z = akira_params.DEFAULT_CCS.Z

  -- current pgm (0-based, device-side); unknown until we send/receive one
  hw.pgm = nil

  return hw
end

function AlesisAkira:set_hw_param(k, v)
  if tab.contains(AlesisAkira.PARAMS, k) then
    if math.type(v) ~= 'integer' or v < 0 or v > 127 then
      return false, "invalid CC number (expected an int in [0, 127])"
    end
  end
  return GenericHw.set_hw_param(self, k, v)
end


-- ------------------------------------------------------------------------
-- API - norns-assignable params

function AlesisAkira:get_nb_params()
  -- pgm, X, Y, Z
  return 4
end

function AlesisAkira:register_params()
  local pgm_p_id = self.fqid .. '_' .. 'pgm'
  params:add_option(pgm_p_id, "Program", akira_params.make_pgm_list())
  params:set_action(pgm_p_id,
                    function(i)
                      if self.inhibit_midi then
                        return
                      end
                      -- NB: the norns param is 1-based, the device value 0-based
                      self:pgm_change(i - 1)
  end)

  for _, knob in ipairs({'X', 'Y', 'Z'}) do
    -- NB: one props table per hw (the fmt closure holds `self`)
    local param_props = {
      [knob] = {
        cc  = self['cc_' .. string.lower(knob)],
        fmt = akira_params.make_fmt(self, knob),
      }
    }
    paramutils.add_param(self, param_props, knob)
  end

  -- REVIEW: dirty trick
  -- for PSETs load on init
  -- we need to refetch the restored pgm number afterwards
  -- notably so that we can refresh the X/Y/Z params labels
  clock.run(function()
      clock.sleep(1)
      pcall(function()
          if self.pgm == nil then
            local saved = params:get(pgm_p_id)
            local default = params:lookup_param(pgm_p_id).default or 1
            if saved ~= default then
              self.pgm = saved - 1
            end
          end
      end)
  end)
end


-- ------------------------------------------------------------------------
-- API - midi

function AlesisAkira:pgm_change(pgm)
  midiutil.send_pgm_change(self.midi_device, self.ch, pgm)
  self:update_state_from_pgm_change(pgm)
end

function AlesisAkira:midi_event(dev, d)
  if d.type == 'program_change' then
    if self.debug then
      print("<- PGM CHANGE - " .. self.fqid .. " - " .. d.val)
    end
    self:update_state_from_pgm_change(d.val)
  elseif d.type == 'cc' then
    -- on-device X/Y/Z knob changes
    if self.debug then
      print("<- CC - " .. self.fqid .. " - #" .. d.cc .. " - " .. d.val)
    end
    local ch_cc_map = self.cc_param_map and self.cc_param_map[d.ch]
    local cc_entry = ch_cc_map and ch_cc_map[d.cc]
    if cc_entry then
      self.inhibit_midi = true
      params:set(cc_entry.p_id, d.val)
      self.inhibit_midi = false
    end
  end
end


-- ------------------------------------------------------------------------

function AlesisAkira:update_state_from_pgm_change(pgm)
  self.pgm = pgm
  self.inhibit_midi = true
  params:set(self.fqid .. '_' .. 'pgm', pgm + 1)
  self.inhibit_midi = false
end


-- ------------------------------------------------------------------------

return AlesisAkira
