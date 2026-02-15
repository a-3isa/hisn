// GENERATED CODE - DO NOT MODIFY BY HAND

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:get_it/get_it.dart' as _i174;
import 'package:injectable/injectable.dart' as _i526;

import 'services/content_scheduler.dart' as _i852;
import 'services/database_service.dart' as _i273;
import 'services/storage_service.dart' as _i318;

extension GetItInjectableX on _i174.GetIt {
// initializes the registration of main-scope dependencies inside of GetIt
  _i174.GetIt init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) {
    final gh = _i526.GetItHelper(
      this,
      environment,
      environmentFilter,
    );
    gh.lazySingleton<_i852.ContentScheduler>(() => _i852.ContentScheduler());
    gh.lazySingleton<_i273.DatabaseService>(() => _i273.DatabaseService());
    gh.lazySingleton<_i318.StorageService>(() => _i318.StorageService());
    return this;
  }
}
