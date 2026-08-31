import 'package:flutter/material.dart';

enum SezareaKioskContentSide { left, right }

/// A single configurable destination or airport announcement.
///
/// The renderer intentionally knows nothing about Haiti-specific copy. Future
/// CMS or API content can be mapped into this model without redesigning the
/// screen saver.
@immutable
class SezareaKioskScene {
  const SezareaKioskScene({
    required this.id,
    required this.assetPath,
    required this.overline,
    required this.title,
    required this.message,
    this.imageAlignment = Alignment.center,
    this.motionBegin = const Offset(-0.012, 0),
    this.motionEnd = const Offset(0.012, 0),
    this.contentSide = SezareaKioskContentSide.left,
    this.lightText = true,
  });

  final String id;
  final String assetPath;
  final String overline;
  final String title;
  final String message;
  final Alignment imageAlignment;
  final Offset motionBegin;
  final Offset motionEnd;
  final SezareaKioskContentSide contentSide;
  final bool lightText;
}

@immutable
class SezareaKioskScreenSaverPlaylist {
  const SezareaKioskScreenSaverPlaylist({
    required this.scenes,
    this.sceneDuration = const Duration(seconds: 8),
    this.transitionDuration = const Duration(milliseconds: 1400),
  });

  final List<SezareaKioskScene> scenes;
  final Duration sceneDuration;
  final Duration transitionDuration;
}

/// Default local playlist. This is the only file that must change when local
/// tourism art or announcements are refreshed.
const defaultSezareaKioskScreenSaverPlaylist = SezareaKioskScreenSaverPlaylist(
  scenes: [
    SezareaKioskScene(
      id: 'welcome-airport',
      assetPath: 'assets/airport_kiosk_header.jpg',
      overline: 'BIENVENUE EN HAÏTI',
      title: 'Votre voyage commence ici',
      message: 'Toussaint Louverture International Airport · Port-au-Prince',
      imageAlignment: Alignment.center,
      motionBegin: Offset(-0.018, 0),
      motionEnd: Offset(0.018, 0),
    ),
    SezareaKioskScene(
      id: 'citadelle',
      assetPath: 'assets/kiosk_saver_citadelle.jpg',
      overline: 'DÉCOUVREZ HAÏTI',
      title: 'Citadelle Laferrière',
      message: 'Un patrimoine monumental au cœur des montagnes du Nord.',
      imageAlignment: Alignment.center,
      motionBegin: Offset(0.012, -0.006),
      motionEnd: Offset(-0.012, 0.006),
      contentSide: SezareaKioskContentSide.right,
    ),
    SezareaKioskScene(
      id: 'jacmel',
      assetPath: 'assets/kiosk_saver_jacmel.jpg',
      overline: 'EXPLOREZ NOS DESTINATIONS',
      title: 'Jacmel',
      message: 'Architecture, art, lumière et douceur caribéenne.',
      imageAlignment: Alignment.centerRight,
      motionBegin: Offset(-0.012, 0),
      motionEnd: Offset(0.014, 0),
    ),
    SezareaKioskScene(
      id: 'mountains-waterfalls',
      assetPath: 'assets/kiosk_saver_waterfalls.jpg',
      overline: 'DÉCOUVREZ HAÏTI',
      title: 'Montagnes & cascades',
      message: 'Respirez. Explorez. Laissez la nature vous surprendre.',
      imageAlignment: Alignment.center,
      motionBegin: Offset(0, 0.014),
      motionEnd: Offset(0, -0.014),
      contentSide: SezareaKioskContentSide.right,
    ),
    SezareaKioskScene(
      id: 'port-au-prince',
      assetPath: 'assets/kiosk_saver_port_au_prince.jpg',
      overline: 'BIENVENUE À PORT-AU-PRINCE',
      title: 'Une capitale connectée',
      message: 'Culture, énergie et horizons ouverts sur la baie.',
      imageAlignment: Alignment.center,
      motionBegin: Offset(-0.014, 0),
      motionEnd: Offset(0.014, 0),
    ),
    SezareaKioskScene(
      id: 'coastline',
      assetPath: 'assets/discover_haiti_banner.jpg',
      overline: 'EXPLOREZ NOS DESTINATIONS',
      title: 'Côtes d’Haïti',
      message: 'Des eaux lumineuses et des rivages inoubliables.',
      imageAlignment: Alignment.centerRight,
      motionBegin: Offset(0.014, 0),
      motionEnd: Offset(-0.014, 0),
      contentSide: SezareaKioskContentSide.right,
    ),
    SezareaKioskScene(
      id: 'live-flights',
      assetPath: 'assets/airport_connectivity_hub.jpg',
      overline: 'VOLS EN DIRECT',
      title: 'Arrivées · Départs',
      message: 'Horaires, portes et informations de voyage en temps réel.',
      imageAlignment: Alignment.center,
      motionBegin: Offset(-0.01, -0.006),
      motionEnd: Offset(0.01, 0.006),
    ),
  ],
);
