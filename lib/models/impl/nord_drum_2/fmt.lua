
local nd2_fmt = {}

-- ------------------------------------------------------------------------

function nd2_fmt.format_balance(param)
  local v = param:get()
  local v2 = v - 64

  local noise = 20
  local tone = 20

  if v2 < 0 then
    tone = tone - util.round(util.linlin(0, 64, 0, 20, math.abs(v2)))
  else
    noise = noise - util.round(util.linlin(0, 64, 0, 20, v2))
  end

  return noise .. "-" .. tone
end

function nd2_fmt.format_basic(param)
  local value = param:get()
  return math.floor(util.linlin(0, 127, 0, 50, value))
end

function nd2_fmt.format_20(param)
  local value = param:get()
  return math.floor(util.linlin(0, 127, 0, 20, value))
end

function nd2_fmt.format_50_bp(param)
  local value = param:get()
  local scaled = math.floor(util.linlin(0, 127, -50, 50, value))
  if scaled > 0 then
    return "+"..scaled
  end
  return scaled
end

function nd2_fmt.format_24_bp(param)
  local value = param:get()
  local scaled = math.floor(util.linlin(0, 127, -24, 24, value))
  if scaled > 0 then
    return "+"..scaled
  end
  return scaled
end

function nd2_fmt.format_99(param)
  local value = param:get()
  return math.floor(util.linlin(0, 127, 0, 99, value))
end

function nd2_fmt.format_pitch(param)
  local value = param:get()
  return value
end

nd2_fmt.TONE_WAVE_DESC = {
  A1 = 'sine',
  A2 = 'triangle',
  A3 = 'saw',
  A4 = 'square',
  A5 = 'square hpf',
  A6 = 'pulse',
  r1 = 'RM 1',
  r2 = 'RM 2',
  t1 = 'T-bridge',
  F1 = 'FM 1',
  F2 = 'FM 2',
  F3 = 'FM 3',
  F4 = 'FM 4',
  F5 = 'FM 5',
  F6 = 'FM 6',
  H1 = 'harmonic res 1',
  H2 = 'harmonic res 2',
  H3 = 'harmonic res 3',
  H4 = 'harmonic res 4',
  H5 = 'harmonic res 5',
  H6 = 'harmonic res 6',
  H7 = 'harmonic res 7',
  P1 = 'tuned perc 1',
  P2 = 'tuned perc 2',
  P3 = 'tuned perc 3',
  P4 = 'tuned perc 4',
  d1 = 'drum head 1',
  d2 = 'drum head 2',
  d3 = 'drum head 3',
  d4 = 'drum head 4',
  d5 = 'drum head 5',
  d6 = 'drum head 6',
  d7 = 'drum head 7',
  d8 = 'drum head 8',
  d9 = 'drum head 9',
  C1 = 'cymbal 1',
  C2 = 'cymbal 2',
  C3 = 'cymbal 3',
}

nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC = {
  r = 'detune modulator',
  F = 'detune operator',
  H = 'resonance center',
  P = 'resonance center',
  d = 'resonance center',
  C = 'tune & filter',
}

nd2_fmt.TONE_WAVE_SPECTRA_DESC = {
  A1 = nil,
  A2 = 'detune 2nd osc',
  A3 = 'detune 2nd osc',
  A4 = 'detune 2nd osc',
  A5 = 'detune 2nd osc',
  A6 = 'initial pulse width',
  r1 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['r'],
  r2 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['r'],
  t1 = 'detune 2nd osc',
  F1 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['F'],
  F2 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['F'],
  F3 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['F'],
  F4 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['F'],
  F5 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['F'],
  F6 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['F'],
  H1 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['H'],
  H2 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['H'],
  H3 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['H'],
  H4 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['H'],
  H5 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['H'],
  H6 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['H'],
  H7 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['H'],
  P1 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['P'],
  P2 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['P'],
  P3 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['P'],
  P4 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['P'],
  d1 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d2 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d3 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d4 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d5 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d6 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d7 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d8 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d9 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  C1 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['C'],
  C2 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['C'],
  C3 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['C'],
}

nd2_fmt.TONE_WAVE_DESC = {
  A1 = 'sine',
  A2 = 'triangle',
  A3 = 'saw',
  A4 = 'square',
  A5 = 'square hpf',
  A6 = 'pulse',
  r1 = 'RM 1',
  r2 = 'RM 2',
  t1 = 'T-bridge',
  F1 = 'FM 1',
  F2 = 'FM 2',
  F3 = 'FM 3',
  F4 = 'FM 4',
  F5 = 'FM 5',
  F6 = 'FM 6',
  H1 = 'harmonic res 1',
  H2 = 'harmonic res 2',
  H3 = 'harmonic res 3',
  H4 = 'harmonic res 4',
  H5 = 'harmonic res 5',
  H6 = 'harmonic res 6',
  H7 = 'harmonic res 7',
  P1 = 'tuned perc 1',
  P2 = 'tuned perc 2',
  P3 = 'tuned perc 3',
  P4 = 'tuned perc 4',
  d1 = 'drum head 1',
  d2 = 'drum head 2',
  d3 = 'drum head 3',
  d4 = 'drum head 4',
  d5 = 'drum head 5',
  d6 = 'drum head 6',
  d7 = 'drum head 7',
  d8 = 'drum head 8',
  d9 = 'drum head 9',
  C1 = 'cymbal 1',
  C2 = 'cymbal 2',
  C3 = 'cymbal 3',
}

nd2_fmt.TONE_WAVES = {
  'A1', 'A2', 'A3', 'A4', 'A5', 'A6',
  'r1', 'r2',
  't1',
  'F1', 'F2', 'F3', 'F4', 'F5', 'F6',
  'H1', 'H2', 'H3', 'H4', 'H5', 'H6', 'H7',
  'P1', 'P2', 'P3', 'P4',
  'd1', 'd2', 'd3', 'd4', 'd5', 'd6', 'd7', 'd8', 'd9',
  'C1', 'C2', 'C3',
}

nd2_fmt.TONE_WAVES_CC_VALS = {
  A1 = 75, A2 = 85, A3 = 79, A4 = 82, A5 = 118, A6 = 121,
  r1 = 124, r2 = 127,
  t1 = 114,
  F1 = 92, F2 = 95, F3 = 98, F4 = 101, F5 = 105, F6 = 108,
  H1 = 0, H2 = 4, H3 = 7, H4 = 10, H5 = 14, H6 = 17, H7 = 20,
  P1 = 49, P2 = 53, P3 = 56, P4 = 59,
  d1 = 23, d2 = 27, d3 = 30, d4 = 33, d5 = 36, d6 = 40, d7 = 43, d8 = 46, d9 = 88,
  C1 = 69, C2 = 72, C3 = 111,
}

nd2_fmt.NOISE_FILTER_TYPES = {
  "LP12", "LP24",
  "bP6", "bP12",
  "HP12", "HP24",
  "HPhc",
}

nd2_fmt.NOISE_FILTER_TYPES_CC_VALS = {
  LP12 = 0, LP24 = 22,
  bP6 = 43, bP12 = 64,
  HP12 = 85, HP24 = 106,
  HPhc = 127,
}

nd2_fmt.CLICK_TYPES = {
  "n1", "n2", "n3", "n4", "n5", "n6", "n7", "n8", "n9",
  "P1", "P2",
}

nd2_fmt.CLICK_TYPES_CC_VALS = {
  n1 = 0, n2 = 4, n3 = 8, n4 = 11, n5 = 15, n6 = 19, n7 = 22, n8 = 26, n9 = 30,
  P1 = 33, P2 = 37, P3 = 40, P4 = 44, P5 = 48, P6 = 51, P7 = 55, P8 = 59, P9 = 62,
  PH1 = 66, PH2 = 69, PH3 = 73, PH4 = 77, PH5 = 80, PH6 = 84, PH7 = 88, PH8 = 91, PH9 = 95,
  C1 = 98, C2 = 102, C3 = 106, C4 = 109, C5 = 113, C6 = 117, C7 = 120, C8 = 124, C9 = 127,
}

nd2_fmt.NOISE_ATTACK_MODES = {
  'AD',
  'LFO1', 'LFO2', 'LFO3',
  'Clap1', 'Clap2', 'Clap3', 'Clap4', 'Clap5', 'Clap6', 'Clap7', 'Clap8', 'Clap9'
}

-- nd2_fmt.EQ_FREQS = {
--   "50" = 0,
--   "70" = 3,
--   "80" = 6,
--   "100" = 8,
--   "120" = 11,
--   "150" = 13,
--   "170" = 16,
--   "200" = 18,
--   "230" = 21,
--   "260" = 23,
--   "330" = 28,
--   "380" = 31,
--   "420" = 34,
--   "470" = 36,
--   "470" = 36,
-- }


-- ------------------------------------------------------------------------

return nd2_fmt
