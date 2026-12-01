-- librarian/model/meng qi wingie2


local Wingie2 = {}
local GenericHw = include('librarian/lib/hw')
setmetatable(Wingie2, {__index = GenericHw})

local KIND = "meng_qi_wingie2"
local SHORTHAND = "wng2"
local DISPLAY_NAME = "Meng Qi Wingie2"


-- -------------------------------------------------------------------------
-- deps

local paramutils = include('librarian/lib/paramutils')


-- -------------------------------------------------------------------------
-- global params

Wingie2.TUNINGS = { '12 Equal Temperament', 'Centaur', 'Harp of New Albion',
                    'Carlos Harmonic', 'Well Tuned Piano', 'Meta Slendro',
                    'Bihexany', 'Hexachordal Dodecaphonic', 'Augmented[12]'}

local LEFT_CH       = 1
local RIGHT_CH      = 2
local LEFT_RIGHT_CH = 3

local CAVE_COUNT = 8

Wingie2.GLOBAL_PARAMS = {
  -- NB: don't expose those 3 as it'd be cumbersome to dynamically re-inject updated channels in voice params
  -- 'left_ch',
  -- 'right_ch',
  -- 'both_ch',
  'global_tuning_offset',
}

Wingie2.GLOBAL_PARAM_PROPS = {
  left_ch = {
    ch = 16,
    cc = 20,
    default = LEFT_CH,
    max = 16,
  },
  right_ch = {
    ch = 16,
    cc = 21,
    default = RIGHT_CH,
    max = 16,
  },
  both_ch = {
    ch = 16,
    cc = 21,
    default = LEFT_RIGHT_CH,
    max = 16,
  },
  global_tuning_offset = {
    ch = 16,
    cc14 = {23, 55},
    default = 0,
    max = 16,
  },

  tuning = {
    disp = "Tuning",
    ch = 13,
    cc = 23,
    opts = Wingie2.TUNINGS,
  },
}


-- -------------------------------------------------------------------------
-- voice params

Wingie2.MODES = {'Polyphony', 'String', 'Bar', 'Cave'}
Wingie2.MODES_CC_VALS = {
  Polyphony = 0,
  String    = 31,
  Bar       = 64,
  Cave      = 96,
}

Wingie2.VOICE_PARAMS = {
  'mode',
  'mix',
  'decay',
  'volume',
}

Wingie2.VOICE_PARAM_PROPS = {
  mode = {
    disp = "Mode",
    cc = 0,
    opts = Wingie2.MODES,
    outfn = function(v)
      return Wingie2.MODES_CC_VALS[Wingie2.MODES[v]]
    end,
  },
  mix = {
    disp = "Mix",
    cc14 = { 11, 43 },
  },
  decay = {
    disp = "Decay Time",
    cc14 = { 1, 33 },
  },
  volume = {
    disp = "Volume",
    cc14 = { 7, 39 },
  },
}


-- ------------------------------------------------------------------------
-- API - exposed object params

Wingie2.PARAMS = {
  "left_channel",
  "right_channel",
  "left_right_channel",
}


-- ------------------------------------------------------------------------
-- API - constructors

function Wingie2.new(MOD_STATE, id, count, midi_device, ch, nb)
  ch = ch or LEFT_RIGHT_CH

  local hw = GenericHw.new(
    {
      kind         = KIND,
      shorthand    = SHORTHAND,
      display_name = DISPLAY_NAME,
      plays_notes  = true,
    },
    MOD_STATE, id, count, midi_device, ch, nb)
  setmetatable(hw, {__index = Wingie2})

  hw.left_ch = LEFT_CH
  hw.right_ch = RIGHT_CH

  hw.supports_notes_off = false

  -- NB: `child_hw` is { left + right (primary ch), left, right }
  hw:add_child('lr')
  hw:add_child('l', hw.left_ch)
  hw:add_child('r', hw.right_ch)

  return hw
end


-- ------------------------------------------------------------------------
-- API - conf params

-- conf param -> { field on hw, index in `child_hw` }
local CH_PARAMS = {
  left_right_channel = { 'ch',       1 },
  left_channel       = { 'left_ch',  2 },
  right_channel      = { 'right_ch', 3 },
}

function Wingie2:set_hw_param(k, v)
  local ch_param = CH_PARAMS[k]
  if ch_param then
    if not GenericHw.is_valid_ch(v) then
      return false, "invalid midi channel (expected an int in 1-16)"
    end
    self[ch_param[1]] = v
    self.child_hw[ch_param[2]].ch = v
    return true
  end

  return GenericHw.set_hw_param(self, k, v)
end


-- ------------------------------------------------------------------------
-- API - norns-assignable params

local VOICES = {
  { id = "lr", desc = "Left + Right" },
  { id = "l",  desc = "Left" },
  { id = "r",  desc = "Right" },
}

function Wingie2:get_nb_params()
  local nb_global_params = #Wingie2.GLOBAL_PARAMS

  -- NB: `+ 1` is for the separators
  local nb_voice_params = #VOICES * (#Wingie2.VOICE_PARAMS + 1)

  -- left & right only
  local nb_cave_params = 2 * CAVE_COUNT

  return nb_global_params + nb_voice_params + nb_cave_params
end

function Wingie2:register_params()
  paramutils.add_params(self, Wingie2.GLOBAL_PARAM_PROPS, Wingie2.GLOBAL_PARAMS)

  for i, v in ipairs(VOICES) do
    -- NB: `child_hw` is in the same order as `VOICES`
    local hw = self.child_hw[i]

    params:add_separator(hw.fqid, v.desc)

    paramutils.add_params(hw, Wingie2.VOICE_PARAM_PROPS, Wingie2.VOICE_PARAMS)
    if v.id == 'l' or v.id == 'r' then
      local ch = (v.id == 'l') and 14 or 15
      for cave=1,CAVE_COUNT do
        local p_id = 'cave_'..cave
        local p_props = {}
        p_props[p_id] = {
          disp = v.desc.." Cave "..cave,
          ch = ch,
          cc14 = { 23 + (cave-1), 55 + (cave-1)},
        }
        paramutils.add_param(hw, p_props, p_id)
      end
    end
  end
end


-- ------------------------------------------------------------------------

return Wingie2
