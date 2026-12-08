import '../../context/data/models/mobile_association_model.dart';
import '../../home/data/models/next_event_model.dart';

class CarpoolRouteArgs {
  const CarpoolRouteArgs({required this.event, this.association});

  final NextEventModel event;
  final MobileAssociationModel? association;
}
