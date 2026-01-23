// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'daily_task.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DailyTaskAdapter extends TypeAdapter<DailyTask> {
  @override
  final int typeId = 10;

  @override
  DailyTask read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DailyTask(
      id: fields[0] as String,
      titleAr: fields[1] as String,
      titleEn: fields[2] as String,
      descriptionAr: fields[3] as String?,
      descriptionEn: fields[4] as String?,
      category: fields[5] as String,
      targetCount: fields[6] as int,
      completedCount: fields[7] as int,
      resetFrequency: fields[8] as String,
      lastCompletedDate: fields[9] as DateTime?,
      iconName: fields[10] as String?,
      sortOrder: fields[11] as int,
      scheduledDate: fields[12] as DateTime?,
      isCustom: fields[13] as bool,
    );
  }

  @override
  void write(BinaryWriter writer, DailyTask obj) {
    writer
      ..writeByte(14)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.titleAr)
      ..writeByte(2)
      ..write(obj.titleEn)
      ..writeByte(3)
      ..write(obj.descriptionAr)
      ..writeByte(4)
      ..write(obj.descriptionEn)
      ..writeByte(5)
      ..write(obj.category)
      ..writeByte(6)
      ..write(obj.targetCount)
      ..writeByte(7)
      ..write(obj.completedCount)
      ..writeByte(8)
      ..write(obj.resetFrequency)
      ..writeByte(9)
      ..write(obj.lastCompletedDate)
      ..writeByte(10)
      ..write(obj.iconName)
      ..writeByte(11)
      ..write(obj.sortOrder)
      ..writeByte(12)
      ..write(obj.scheduledDate)
      ..writeByte(13)
      ..write(obj.isCustom);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DailyTaskAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
