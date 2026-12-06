// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'attraction_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class AttractionModelAdapter extends TypeAdapter<AttractionModel> {
  @override
  final int typeId = 0;

  @override
  AttractionModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return AttractionModel(
      id: fields[0] as String,
      name: fields[1] as String,
      category: fields[2] as String,
      subtitleCategory: fields[3] as String,
      description: fields[4] as String,
      address: fields[5] as String,
      imageUrl: fields[6] as String,
      rating: fields[7] as double,
      reviewCount: fields[8] as int,
      latitude: fields[9] as double,
      longitude: fields[10] as double,
      distanceMeters: fields[11] as double,
      isOpenNow: fields[12] as bool,
      isIndoor: fields[13] as bool,
      isRecommended: fields[14] as bool,
      geofenceRadiusMeters: fields[15] as double,
      isInVisitList: fields[16] as bool,
      isVisited: fields[17] as bool,
    );
  }

  @override
  void write(BinaryWriter writer, AttractionModel obj) {
    writer
      ..writeByte(18)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.category)
      ..writeByte(3)
      ..write(obj.subtitleCategory)
      ..writeByte(4)
      ..write(obj.description)
      ..writeByte(5)
      ..write(obj.address)
      ..writeByte(6)
      ..write(obj.imageUrl)
      ..writeByte(7)
      ..write(obj.rating)
      ..writeByte(8)
      ..write(obj.reviewCount)
      ..writeByte(9)
      ..write(obj.latitude)
      ..writeByte(10)
      ..write(obj.longitude)
      ..writeByte(11)
      ..write(obj.distanceMeters)
      ..writeByte(12)
      ..write(obj.isOpenNow)
      ..writeByte(13)
      ..write(obj.isIndoor)
      ..writeByte(14)
      ..write(obj.isRecommended)
      ..writeByte(15)
      ..write(obj.geofenceRadiusMeters)
      ..writeByte(16)
      ..write(obj.isInVisitList)
      ..writeByte(17)
      ..write(obj.isVisited);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AttractionModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
