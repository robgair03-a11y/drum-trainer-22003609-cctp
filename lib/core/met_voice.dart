import 'package:flutter/material.dart';

enum MetVoice { square, block, headKnock, mouthPop, practicePad, tick, clock, weird }

class VoiceNotes {
  //need a hi and a lo note to have the accented clicks on beat 1
  final int lo;
  final int hi;
  const VoiceNotes(this.lo, this.hi);
}

// assigns the voices a unique midi number for playback
const Map<MetVoice, VoiceNotes> kVoiceNotes = {
  MetVoice.square: VoiceNotes(60, 61),
  MetVoice.block: VoiceNotes(62, 63),
  MetVoice.headKnock: VoiceNotes(64, 65),
  MetVoice.mouthPop: VoiceNotes(66, 67),
  MetVoice.practicePad: VoiceNotes(68, 69),
  MetVoice.tick: VoiceNotes(70, 71),
  MetVoice.clock: VoiceNotes(76, 75),
  MetVoice.weird: VoiceNotes(72, 73),
};

const String kVoicePrefKey = 'metronome_selected_voice';

//assigns the names for the menu
const Map<MetVoice, String> _kVoiceLabels = {
  MetVoice.square: 'Square',
  MetVoice.block: 'Block',
  MetVoice.headKnock: 'HeadKnock',
  MetVoice.mouthPop: 'MouthPop',
  MetVoice.practicePad: 'PracticePad',
  MetVoice.tick: 'Tick',
  MetVoice.clock: 'Clock',
  MetVoice.weird: 'Weird',
};

//assigns the icons for the menu
const Map<MetVoice, IconData> _kVoiceIcons = {
  MetVoice.square: Icons.crop_square,
  MetVoice.block: Icons.view_module,
  MetVoice.headKnock: Icons.psychology_alt,
  MetVoice.mouthPop: Icons.emoji_emotions,
  MetVoice.practicePad: Icons.album,
  MetVoice.tick: Icons.check_circle,
  MetVoice.clock: Icons.access_time,
  MetVoice.weird: Icons.blur_on,
};

String voiceLabel(MetVoice v) => _kVoiceLabels[v] ?? 'Voice';
IconData voiceIcon(MetVoice v) => _kVoiceIcons[v] ?? Icons.music_note;

// define the order that the options are displayed in
const List<MetVoice> kVoiceDisplayOrder = [
  MetVoice.square,
  MetVoice.block,
  MetVoice.headKnock,
  MetVoice.mouthPop,
  MetVoice.practicePad,
  MetVoice.tick,
  MetVoice.clock,
  MetVoice.weird,
];