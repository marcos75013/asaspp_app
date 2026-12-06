import 'package:flutter/material.dart';
import 'palanquee_page.dart';
import 'diving_signs_page.dart';
import 'briefing_page.dart';
import 'equipment_page.dart';
import 'risk_classification_page.dart';
import 'gas_consumption_page.dart';
import 'instrument_page.dart';
import 'dive_profile_page.dart';
import 'buoyancy_page.dart';
import 'lung_ballast_page.dart';
import 'orientation_page.dart';
import 'physics_page.dart';
import 'incident_page.dart';
import 'mission_preparation_page.dart';
import 'rifap_page.dart';
import 'prerogatives_page.dart';
import 'nitrox_page.dart';
import 'marine_biology_page.dart';
import 'eco_diving_page.dart';

final academyDestinations = <String, Widget Function(int clubId)>{
  'ma-palanquee': (clubId) => PalanqueePage(clubId: clubId),
  'signes-de-plongee': (clubId) => DivingSignsPage(clubId: clubId),
  'briefing-de-plongee': (clubId) => BriefingPage(clubId: clubId),
  'risques-de-plongee': (clubId) => RiskClassificationPage(clubId: clubId),
  'gestion-des-gaz': (clubId) => GasConsumptionPage(clubId: clubId),
  'profil-de-plongee': (clubId) => DiveProfilePage(clubId: clubId),
  'maitrise-ton-gilet': (clubId) => BuoyancyPage(clubId: clubId),
  'poumon-ballast': (clubId) => LungBallastPage(clubId: clubId),
  'mission-orientation': (clubId) => OrientationPage(clubId: clubId),
  'laboratoire-physique': (clubId) => PhysicsPage(clubId: clubId),
  'detective-des-incidents': (clubId) => IncidentPage(clubId: clubId),
  'mission-rifap': (clubId) => RifapPage(clubId: clubId),
  'qui-peut-plonger-ou': (clubId) => PrerogativesPage(clubId: clubId),
  'nitrox-challenge': (clubId) => NitroxPage(clubId: clubId),
  'biologie-marine': (clubId) => MarineBiologyPage(clubId: clubId),
  'ecoplongee': (clubId) => EcoDivingPage(clubId: clubId),
  'mission-preparation': (clubId) => MissionPreparationPage(clubId: clubId),
  'mission-immersion': (clubId) => MissionPreparationPage(clubId: clubId),
  'season-preparation': (clubId) =>
      MissionPreparationPage(clubId: clubId, season: true),
  'season-immersion': (clubId) =>
      MissionPreparationPage(clubId: clubId, season: true),
  for (final game in EquipmentGame.values)
    game.id: (clubId) => EquipmentPage(clubId: clubId, game: game),
  for (final game in InstrumentGame.values)
    game.id: (clubId) => InstrumentPage(game: game, clubId: clubId),
};
