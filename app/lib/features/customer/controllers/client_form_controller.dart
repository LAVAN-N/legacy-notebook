import 'dart:developer' as developer;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/place.dart';
import '../../../data/models/area.dart';
import '../../../data/repositories/customer_repository.dart';
import '../../../data/repositories/route_repository.dart';
import '../../../data/providers.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../../data/models/nominee.dart';
import '../../../data/models/id_proof.dart';
import '../../../data/models/location.dart';
import '../../../core/services/sync_outbox.dart';
import '../../../core/utils/uuid.dart';
import 'customer_controller.dart';

class NewClientFormState {
  NewClientFormState({
    this.editingCustomerId,
    this.weekdayId = '',
    this.selectedWeekday = '',
    this.placeId = '',
    this.areaId = '',
    this.name = '',
    this.phone = '',
    this.alternatePhone = '',
    this.address = '',
    this.landmark = '',
    this.profileUrl,
    this.nominees = const [],
    this.idProofs = const [],
    this.location,
    this.errors = const {},
    this.places = const [],
    this.areas = const [],
    this.isLoading = false,
    this.residenceType,
    this.yearsAtAddress,
    this.placePhotos = const [],
    this.notes = '',
  });

  final String? editingCustomerId;
  final String weekdayId;
  final String selectedWeekday;
  final String placeId;
  final String areaId;
  final String name;
  final String phone;
  final String alternatePhone;
  final String address;
  final String landmark;
  final String? profileUrl;
  final List<Nominee> nominees;
  final List<IdProof> idProofs;
  final Location? location;
  final Map<String, String> errors;
  final List<Place> places;
  final List<Area> areas;
  final bool isLoading;
  final String? residenceType;
  final int? yearsAtAddress;
  final List<String> placePhotos;
  final String notes;

  NewClientFormState copyWith({
    String? editingCustomerId,
    String? weekdayId,
    String? selectedWeekday,
    String? placeId,
    String? areaId,
    String? name,
    String? phone,
    String? alternatePhone,
    String? address,
    String? landmark,
    String? profileUrl,
    List<Nominee>? nominees,
    List<IdProof>? idProofs,
    Location? location,
    Map<String, String>? errors,
    List<Place>? places,
    List<Area>? areas,
    bool? isLoading,
    String? residenceType,
    int? yearsAtAddress,
    List<String>? placePhotos,
    String? notes,
  }) {
    return NewClientFormState(
      editingCustomerId: editingCustomerId ?? this.editingCustomerId,
      weekdayId: weekdayId ?? this.weekdayId,
      selectedWeekday: selectedWeekday ?? this.selectedWeekday,
      placeId: placeId ?? this.placeId,
      areaId: areaId ?? this.areaId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      alternatePhone: alternatePhone ?? this.alternatePhone,
      address: address ?? this.address,
      landmark: landmark ?? this.landmark,
      profileUrl: profileUrl ?? this.profileUrl,
      nominees: nominees ?? this.nominees,
      idProofs: idProofs ?? this.idProofs,
      location: location ?? this.location,
      errors: errors ?? this.errors,
      places: places ?? this.places,
      areas: areas ?? this.areas,
      isLoading: isLoading ?? this.isLoading,
      residenceType: residenceType ?? this.residenceType,
      yearsAtAddress: yearsAtAddress ?? this.yearsAtAddress,
      placePhotos: placePhotos ?? this.placePhotos,
      notes: notes ?? this.notes,
    );
  }
}

class NewClientController extends StateNotifier<NewClientFormState> {
  NewClientController({
    required this.customerRepo,
    required this.routeRepo,
    required this.ref,
  }) : super(NewClientFormState()) {
    _initialize();
  }

  final CustomerRepository customerRepo;
  final RouteRepository routeRepo;
  final Ref ref;

  Future<void> _initialize() async {
    // Initialize with today's weekday
    final now = DateTime.now();
    final weekdayNames = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
    final todayName = weekdayNames[now.weekday % 7];
    
    final weekdayId = getWeekdayIdByName(todayName);
    state = state.copyWith(selectedWeekday: todayName, weekdayId: weekdayId);
    
    await setWeekday(weekdayId, todayName);
  }

  String getWeekdayIdByName(String name) {
    // Map weekday name to ID
    final map = {
      'Monday': 'w-1',
      'Tuesday': 'w-2',
      'Wednesday': 'w-3',
      'Thursday': 'w-4',
      'Friday': 'w-5',
      'Saturday': 'w-6',
      'Sunday': 'w-7',
    };
    return map[name] ?? 'w-1';
  }

  Future<void> setWeekday(String weekdayId, String weekdayName) async {
    state = state.copyWith(
      weekdayId: weekdayId,
      selectedWeekday: weekdayName,
      placeId: '',
      areaId: '',
      areas: const [],
      errors: {},
    );
    
    final places = await routeRepo.getPlacesByWeekday(weekdayId);
    state = state.copyWith(places: places);
  }

  Future<void> setPlace(String placeId) async {
    state = state.copyWith(placeId: placeId, areaId: '', errors: {});
    
    final areas = await routeRepo.getAreasByPlace(placeId);
    state = state.copyWith(areas: areas);
  }

  void setArea(String areaId) {
    state = state.copyWith(areaId: areaId, errors: {});
  }

  void syncFromInputs({
    String? name,
    String? phone,
    String? alternatePhone,
    String? address,
    String? landmark,
    String? notes,
  }) {
    state = state.copyWith(
      name: name != null ? name.trim() : state.name,
      phone: phone != null ? phone.trim() : state.phone,
      alternatePhone: alternatePhone != null ? alternatePhone.trim() : state.alternatePhone,
      address: address != null ? address.trim() : state.address,
      landmark: landmark != null ? landmark.trim() : state.landmark,
      notes: notes != null ? notes.trim() : state.notes,
    );
  }

  void setName(String name) {
    if (state.name == name && state.errors['name'] == null) return;
    final newErrors = Map<String, String>.from(state.errors)..remove('name');
    state = state.copyWith(name: name, errors: newErrors);
  }

  void setPhone(String phone) {
    if (state.phone == phone && state.errors['phone'] == null) return;
    final cleaned = phone.replaceAll(RegExp(r'\D'), '');
    String formatted = cleaned;
    if (cleaned.length >= 5) {
      formatted = '${cleaned.substring(0, cleaned.length - 5)} ${cleaned.substring(cleaned.length - 5)}';
    }
    final newErrors = Map<String, String>.from(state.errors)..remove('phone');
    state = state.copyWith(phone: formatted, errors: newErrors);
  }

  void setAlternatePhone(String phone) {
    if (state.alternatePhone == phone) return;
    state = state.copyWith(alternatePhone: phone);
  }

  void setAddress(String address) {
    if (state.address == address && state.errors['address'] == null) return;
    final newErrors = Map<String, String>.from(state.errors)..remove('address');
    state = state.copyWith(address: address, errors: newErrors);
  }

  void setLandmark(String landmark) {
    if (state.landmark == landmark) return;
    state = state.copyWith(landmark: landmark);
  }

  void setResidenceType(String? residenceType) {
    if (state.residenceType == residenceType) return;
    state = state.copyWith(residenceType: residenceType);
  }

  void setYearsAtAddress(int? years) {
    if (state.yearsAtAddress == years) return;
    state = state.copyWith(yearsAtAddress: years);
  }

  void setPlacePhotos(List<String> photos) {
    state = state.copyWith(placePhotos: photos.take(5).toList());
  }

  void removePlacePhotoAt(int index) {
    if (index < 0 || index >= state.placePhotos.length) return;
    final next = List<String>.from(state.placePhotos)..removeAt(index);
    state = state.copyWith(placePhotos: next);
  }

  void setNotes(String notes) {
    if (state.notes == notes) return;
    state = state.copyWith(notes: notes);
  }

  void addNominee(Nominee nominee) {
    if (state.nominees.length >= 3) return;
    state = state.copyWith(nominees: [...state.nominees, nominee]);
  }

  void updateNominee(String id, Nominee updatedNominee) {
    final newNominees = state.nominees.map((n) => n.id == id ? updatedNominee : n).toList();
    state = state.copyWith(nominees: newNominees);
  }

  void removeNominee(String id) {
    final newNominees = state.nominees.where((n) => n.id != id).toList();
    state = state.copyWith(nominees: newNominees);
  }

  void setLocation(Location? location) {
    if (location == null) {
      state = NewClientFormState(
        weekdayId: state.weekdayId,
        selectedWeekday: state.selectedWeekday,
        placeId: state.placeId,
        areaId: state.areaId,
        name: state.name,
        phone: state.phone,
        alternatePhone: state.alternatePhone,
        address: state.address,
        landmark: state.landmark,
        nominees: state.nominees,
        idProofs: state.idProofs,
        location: null,
        errors: state.errors,
        places: state.places,
        areas: state.areas,
        isLoading: state.isLoading,
      );
    } else {
      state = state.copyWith(location: location);
    }
  }

  void addIdProof(IdProof proof) {
    if (state.idProofs.length >= 3) return;
    state = state.copyWith(idProofs: [...state.idProofs, proof]);
  }

  void removeIdProof(String id) {
    state = state.copyWith(
      idProofs: state.idProofs.where((p) => p.id != id).toList(),
    );
  }

  Future<Place?> addNewPlace(String placeName) async {
    if (placeName.isEmpty || state.weekdayId.isEmpty) return null;
    
    try {
      final newPlace = await routeRepo.addPlace(
        weekdayId: state.weekdayId,
        name: placeName,
      );
      
      final updated = [...state.places, newPlace];
      state = state.copyWith(places: updated);
      return newPlace;
    } catch (e, stack) {
      developer.log('ERROR adding place', error: e, stackTrace: stack);
      return null;
    }
  }

  Future<Area?> addNewArea(String areaName) async {
    if (areaName.isEmpty || state.placeId.isEmpty) return null;
    
    try {
      final newArea = await routeRepo.addArea(
        placeId: state.placeId,
        name: areaName,
      );
      
      final updated = [...state.areas, newArea];
      state = state.copyWith(areas: updated);
      return newArea;
    } catch (e, stack) {
      developer.log('ERROR adding area', error: e, stackTrace: stack);
      return null;
    }
  }

  Future<void> editPlace(String placeId, String newName) async {
    try {
      final configRepo = ref.read(configRepositoryProvider);
      final places = await configRepo.getPlaces();
      Place? editedPlace;
      int sortOrder = 0;
      final updatedPlaces = [
        for (var i = 0; i < places.length; i++)
          if (places[i].id == placeId)
            (() {
              editedPlace = places[i].copyWith(name: newName);
              sortOrder = i;
              return editedPlace!;
            })()
          else
            places[i],
      ];
      await configRepo.savePlaces(updatedPlaces);
      if (editedPlace != null) {
        await SyncOutboxService.instance.enqueue(
          entityType: 'place',
          entityId: editedPlace!.id,
          operation: 'upsert',
          payload: {
            'id': editedPlace!.id,
            'weekday_id': editedPlace!.weekdayId,
            'name': editedPlace!.name,
            'sort_order': sortOrder,
          },
          idempotencyKey: 'place_${editedPlace!.id}_upsert_${UuidUtils.generate()}',
        );
      }
      // Reload places for the current weekday
      final updatedPlacesForWeekday = await routeRepo.getPlacesByWeekday(state.weekdayId);
      state = state.copyWith(places: updatedPlacesForWeekday);
    } catch (e, stack) {
      developer.log('ERROR editing place', error: e, stackTrace: stack);
    }
  }

  Future<String?> deletePlace(String placeId) async {
    try {
      final customers = await customerRepo.getAllCustomers();
      final assignedCount = customers.where((c) => c.placeId == placeId).length;
      if (assignedCount > 0) {
        return 'Cannot delete: $assignedCount client(s) assigned to this place. Reassign them first.';
      }

      final configRepo = ref.read(configRepositoryProvider);
      final places = await configRepo.getPlaces();
      final updatedPlaces = places.where((p) => p.id != placeId).toList();
      await configRepo.savePlaces(updatedPlaces);
      
      // Also delete areas associated with this place
      final areas = await configRepo.getAreas();
      final deletedAreas = areas.where((a) => a.placeId == placeId).toList();
      final updatedAreas = areas.where((a) => a.placeId != placeId).toList();
      await configRepo.saveAreas(updatedAreas);

      for (final a in deletedAreas) {
        await SyncOutboxService.instance.enqueue(
          entityType: 'area',
          entityId: a.id,
          operation: 'delete',
          payload: {'id': a.id},
          idempotencyKey: 'area_${a.id}_delete_${UuidUtils.generate()}',
        );
      }
      await SyncOutboxService.instance.enqueue(
        entityType: 'place',
        entityId: placeId,
        operation: 'delete',
        payload: {'id': placeId},
        idempotencyKey: 'place_${placeId}_delete_${UuidUtils.generate()}',
      );
      
      // Clear selected place if deleted
      final newPlaceId = state.placeId == placeId ? '' : state.placeId;
      state = state.copyWith(placeId: newPlaceId, areaId: newPlaceId == '' ? '' : state.areaId);
      
      // Reload places & areas
      final updatedPlacesForWeekday = await routeRepo.getPlacesByWeekday(state.weekdayId);
      final updatedAreasForPlace = newPlaceId.isEmpty ? <Area>[] : await routeRepo.getAreasByPlace(newPlaceId);
      state = state.copyWith(places: updatedPlacesForWeekday, areas: updatedAreasForPlace);
      return null;
    } catch (e, stack) {
      developer.log('ERROR deleting place', error: e, stackTrace: stack);
      return 'Failed to delete place';
    }
  }

  Future<void> editArea(String areaId, String newName) async {
    try {
      final configRepo = ref.read(configRepositoryProvider);
      final areas = await configRepo.getAreas();
      Area? editedArea;
      int sortOrder = 0;
      final updatedAreas = [
        for (var i = 0; i < areas.length; i++)
          if (areas[i].id == areaId)
            (() {
              editedArea = areas[i].copyWith(name: newName);
              sortOrder = i;
              return editedArea!;
            })()
          else
            areas[i],
      ];
      await configRepo.saveAreas(updatedAreas);
      if (editedArea != null) {
        await SyncOutboxService.instance.enqueue(
          entityType: 'area',
          entityId: editedArea!.id,
          operation: 'upsert',
          payload: {
            'id': editedArea!.id,
            'place_id': editedArea!.placeId,
            'name': editedArea!.name,
            'sort_order': sortOrder,
          },
          idempotencyKey: 'area_${editedArea!.id}_upsert_${UuidUtils.generate()}',
        );
      }
      // Reload areas for the current place
      final updatedAreasForPlace = await routeRepo.getAreasByPlace(state.placeId);
      state = state.copyWith(areas: updatedAreasForPlace);
    } catch (e, stack) {
      developer.log('ERROR editing area', error: e, stackTrace: stack);
    }
  }

  Future<String?> deleteArea(String areaId) async {
    try {
      final customers = await customerRepo.getAllCustomers();
      final assignedCount = customers.where((c) => c.areaId == areaId).length;
      if (assignedCount > 0) {
        return 'Cannot delete: $assignedCount client(s) assigned to this area. Reassign them first.';
      }

      final configRepo = ref.read(configRepositoryProvider);
      final areas = await configRepo.getAreas();
      final updatedAreas = areas.where((a) => a.id != areaId).toList();
      await configRepo.saveAreas(updatedAreas);
      await SyncOutboxService.instance.enqueue(
        entityType: 'area',
        entityId: areaId,
        operation: 'delete',
        payload: {'id': areaId},
        idempotencyKey: 'area_${areaId}_delete_${UuidUtils.generate()}',
      );
      
      // Clear selected area if deleted
      final newAreaId = state.areaId == areaId ? '' : state.areaId;
      state = state.copyWith(areaId: newAreaId);
      
      // Reload areas
      final updatedAreasForPlace = await routeRepo.getAreasByPlace(state.placeId);
      state = state.copyWith(areas: updatedAreasForPlace);
      return null;
    } catch (e, stack) {
      developer.log('ERROR deleting area', error: e, stackTrace: stack);
      return 'Failed to delete area';
    }
  }

  Map<String, String> _validate() {
    final errors = <String, String>{};

    // Route placement
    if (state.weekdayId.isEmpty) {
      errors['weekday'] = 'Please select a weekday';
    }
    if (state.placeId.isEmpty) {
      errors['place'] = 'Please select a place';
    }
    if (state.areaId.isEmpty) {
      errors['area'] = 'Please select an area';
    }

    // Customer details
    if (state.name.isEmpty) {
      errors['name'] = 'Name is required';
    } else if (state.name.length > 80) {
      errors['name'] = 'Name must be ≤ 80 characters';
    }

    if (state.phone.isEmpty) {
      errors['phone'] = 'Phone is required';
    } else {
      final cleaned = state.phone.replaceAll(RegExp(r'\D'), '');
      if (!RegExp(r'^[6-9]\d{9}$').hasMatch(cleaned)) {
        errors['phone'] = 'Phone must be 10 digits, starting with 6-9';
      }
    }

    if (state.address.isEmpty) {
      errors['address'] = 'Address is required';
    } else if (state.address.length > 240) {
      errors['address'] = 'Address must be ≤ 240 characters';
    }

    return errors;
  }

  Future<void> prepopulateForm(Customer customer) async {
    final places = await routeRepo.getPlacesByWeekday(customer.weekdayId);
    final areas = await routeRepo.getAreasByPlace(customer.placeId);

    final map = {
      'w-1': 'Monday',
      'w-2': 'Tuesday',
      'w-3': 'Wednesday',
      'w-4': 'Thursday',
      'w-5': 'Friday',
      'w-6': 'Saturday',
      'w-7': 'Sunday',
    };
    final weekdayName = map[customer.weekdayId] ?? 'Monday';

    state = NewClientFormState(
      editingCustomerId: customer.id,
      weekdayId: customer.weekdayId,
      selectedWeekday: weekdayName,
      placeId: customer.placeId,
      areaId: customer.areaId,
      name: customer.name,
      phone: customer.phone,
      alternatePhone: customer.alternatePhone ?? '',
      address: customer.address,
      landmark: customer.landmark ?? '',
      profileUrl: customer.profileUrl,
      nominees: customer.nominees,
      idProofs: customer.idProofs,
      location: customer.location,
      places: places,
      areas: areas,
      residenceType: customer.residenceType,
      yearsAtAddress: customer.yearsAtAddress,
      placePhotos: customer.placePhotos,
      notes: customer.notes ?? '',
    );
  }

  Future<Customer?> _saveCustomer() async {
    if (state.isLoading) return null;

    final errors = _validate();
    if (errors.isNotEmpty) {
      state = state.copyWith(errors: errors);
      return null;
    }

    state = state.copyWith(isLoading: true);

    try {
      Customer customer;
      if (state.editingCustomerId != null) {
        final existing = await customerRepo.getCustomerById(state.editingCustomerId!);
        if (existing == null) {
          throw Exception('Customer not found');
        }
        final locUrl = state.location != null
            ? 'https://maps.google.com/?q=${state.location!.lat},${state.location!.lng}'
            : null;
        customer = existing.copyWith(
          name: state.name,
          phone: state.phone.replaceAll(RegExp(r'\D'), ''),
          alternatePhone: state.alternatePhone.isNotEmpty ? state.alternatePhone : null,
          address: state.address,
          landmark: state.landmark.isNotEmpty ? state.landmark : null,
          profileUrl: state.profileUrl,
          weekdayId: state.weekdayId,
          placeId: state.placeId,
          areaId: state.areaId,
          nominees: state.nominees,
          idProofs: state.idProofs,
          location: state.location,
          locationUrl: locUrl,
          residenceType: state.residenceType,
          yearsAtAddress: state.yearsAtAddress,
          placePhotos: state.placePhotos,
          notes: state.notes.isNotEmpty ? state.notes : null,
        );
        await customerRepo.updateCustomer(customer);
      } else {
        customer = await customerRepo.addCustomer(
          name: state.name,
          phone: state.phone.replaceAll(RegExp(r'\D'), ''),
          alternatePhone: state.alternatePhone.isNotEmpty ? state.alternatePhone : null,
          address: state.address,
          landmark: state.landmark.isNotEmpty ? state.landmark : null,
          weekdayId: state.weekdayId,
          placeId: state.placeId,
          areaId: state.areaId,
          nominees: state.nominees,
          idProofs: state.idProofs,
          location: state.location,
          notes: state.notes.isNotEmpty ? state.notes : null,
          residenceType: state.residenceType,
          yearsAtAddress: state.yearsAtAddress,
          placePhotos: state.placePhotos,
          profileUrl: state.profileUrl,
        );
      }

      state = state.copyWith(isLoading: false);
      ref.invalidate(dashboardControllerProvider);
      ref.invalidate(customerDetailControllerProvider(customer.id));
      return customer;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errors: {'submit': e.toString()},
      );
      return null;
    }
  }

  Future<Customer?> createAndSale() => _saveCustomer();

  Future<Customer?> createOnly() => _saveCustomer();


  void saveFormState() {
    // Preserve form state for UNDO (state is already preserved by StateNotifier)
  }

  void resetForm() {
    state = NewClientFormState();
    _initialize();
  }

  void setProfileUrl(String? path) {
    state = state.copyWith(profileUrl: path);
  }

  bool get isDirty {
    return state.name.isNotEmpty ||
        state.phone.isNotEmpty ||
        state.address.isNotEmpty ||
        state.placeId.isNotEmpty ||
        state.nominees.isNotEmpty ||
        (state.profileUrl != null && state.profileUrl!.isNotEmpty);
  }
}

final newClientControllerProvider = StateNotifierProvider<NewClientController, NewClientFormState>((ref) {
  final customerRepo = ref.watch(customerRepositoryProvider);
  final routeRepo = ref.watch(routeRepositoryProvider);
  
  return NewClientController(
    customerRepo: customerRepo,
    routeRepo: routeRepo,
    ref: ref,
  );
});
