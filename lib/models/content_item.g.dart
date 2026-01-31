// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'content_item.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ContentItemAdapter extends TypeAdapter<ContentItem> {
  @override
  final int typeId = 0;

  @override
  ContentItem read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ContentItem(
      id: fields[0] as String,
      type: fields[1] as String,
      category: fields[2] as String,
      arabic: fields[3] as String?,
      transliteration: fields[4] as String?,
      reference: fields[6] as String,
      source: fields[7] as String?,
      length: fields[8] as String,
      tone: fields[9] as String,
      ayahUQnumber: fields[10] as int?,
      page: fields[11] as int?,
      categoryId: fields[12] as int?,
      endAyahNum: fields[13] as int?,
    );
  }

  @override
  void write(BinaryWriter writer, ContentItem obj) {
    writer
      ..writeByte(13)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.type)
      ..writeByte(2)
      ..write(obj.category)
      ..writeByte(3)
      ..write(obj.arabic)
      ..writeByte(4)
      ..write(obj.transliteration)
      ..writeByte(6)
      ..write(obj.reference)
      ..writeByte(7)
      ..write(obj.source)
      ..writeByte(8)
      ..write(obj.length)
      ..writeByte(9)
      ..write(obj.tone)
      ..writeByte(10)
      ..write(obj.ayahUQnumber)
      ..writeByte(11)
      ..write(obj.page)
      ..writeByte(12)
      ..write(obj.categoryId)
      ..writeByte(13)
      ..write(obj.endAyahNum);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ContentItemAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
