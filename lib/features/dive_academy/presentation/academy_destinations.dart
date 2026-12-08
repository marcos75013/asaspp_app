import 'package:flutter/material.dart';
import '../data/academy_game_api.dart';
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

final academyDestinations =
    <
      String,
      Widget Function(int clubId, {String? exerciseId, AcademyGameApi? api})
    >{
      'ma-palanquee': (clubId, {exerciseId, api}) =>
          PalanqueePage(clubId: clubId, api: api, exerciseId: exerciseId),
      'signes-de-plongee': (clubId, {exerciseId, api}) =>
          DivingSignsPage(clubId: clubId, api: api, exerciseId: exerciseId),
      'briefing-de-plongee': (clubId, {exerciseId, api}) =>
          BriefingPage(clubId: clubId, api: api, exerciseId: exerciseId),
      'risques-de-plongee': (clubId, {exerciseId, api}) =>
          RiskClassificationPage(clubId: clubId, api: api),
      'gestion-des-gaz': (clubId, {exerciseId, api}) =>
          GasConsumptionPage(clubId: clubId, api: api, exerciseId: exerciseId),
      'profil-de-plongee': (clubId, {exerciseId, api}) =>
          DiveProfilePage(clubId: clubId, api: api),
      'maitrise-ton-gilet': (clubId, {exerciseId, api}) =>
          BuoyancyPage(clubId: clubId, api: api, exerciseId: exerciseId),
      'poumon-ballast': (clubId, {exerciseId, api}) =>
          LungBallastPage(clubId: clubId, api: api, exerciseId: exerciseId),
      'mission-orientation': (clubId, {exerciseId, api}) =>
          OrientationPage(clubId: clubId, api: api, exerciseId: exerciseId),
      'laboratoire-physique': (clubId, {exerciseId, api}) =>
          PhysicsPage(clubId: clubId, api: api, exerciseId: exerciseId),
      'detective-des-incidents': (clubId, {exerciseId, api}) =>
          IncidentPage(clubId: clubId, api: api, exerciseId: exerciseId),
      'mission-rifap': (clubId, {exerciseId, api}) =>
          RifapPage(clubId: clubId, api: api, exerciseId: exerciseId),
      'qui-peut-plonger-ou': (clubId, {exerciseId, api}) =>
          PrerogativesPage(clubId: clubId, api: api, exerciseId: exerciseId),
      'nitrox-challenge': (clubId, {exerciseId, api}) =>
          NitroxPage(clubId: clubId, api: api, exerciseId: exerciseId),
      'biologie-marine': (clubId, {exerciseId, api}) =>
          MarineBiologyPage(clubId: clubId, api: api, exerciseId: exerciseId),
      'ecoplongee': (clubId, {exerciseId, api}) =>
          EcoDivingPage(clubId: clubId, api: api, exerciseId: exerciseId),
      'mission-preparation': (clubId, {exerciseId, api}) =>
          MissionPreparationPage(clubId: clubId, api: api),
      'mission-immersion': (clubId, {exerciseId, api}) =>
          MissionPreparationPage(
            clubId: clubId,
            api: api,
            forImmersion: exerciseId != null,
          ),
      'season-preparation': (clubId, {exerciseId, api}) =>
          MissionPreparationPage(clubId: clubId, api: api, season: true),
      'season-immersion': (clubId, {exerciseId, api}) => MissionPreparationPage(
        clubId: clubId,
        api: api,
        season: true,
        forImmersion: exerciseId != null,
      ),
      for (final game in EquipmentGame.values)
        game.id: (clubId, {exerciseId, api}) =>
            EquipmentPage(clubId: clubId, api: api, game: game),
      for (final game in InstrumentGame.values)
        game.id: (clubId, {exerciseId, api}) => InstrumentPage(
          game: game,
          clubId: clubId,
          api: api,
          exerciseId: exerciseId,
        ),
    };
