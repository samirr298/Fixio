import 'package:cloud_firestore/cloud_firestore.dart';
import '../model/service_model.dart';

class ServiceFirestoreService {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  Future<List<Service>> getServices() async{
    final snapshot = await _firestore.collection('services').get();
    return snapshot.docs.map((doc) {
      return Service.fromMap(doc.id, doc.data());
    }).toList();
  }
  Future<List<Service>> getServicesByCategory(String categoryId)
  async{
    final snapshot = await _firestore.collection('services').where('categoryId',isEqualTo: categoryId).where('isActive', isEqualTo: true).get();
    return snapshot.docs.map((doc) {
      return Service.fromMap(doc.id, doc.data());
    }).toList();
  }
  Future<String> addService(Service service) async {
    final docRef = await _firestore
        .collection('services')
        .add(service.toMap());

    return docRef.id;
  }
}