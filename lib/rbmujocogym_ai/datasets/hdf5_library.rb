# frozen_string_literal: true

require 'ffi'

module RbMuJoCoGymAI
  module Datasets
    # Funkcje biblioteki libhdf5 potrzebne do zbiorów Minari. Plik biblioteki można wskazać zmienną HDF5_LIB.
    #
    # @private
    module HDF5Library
      extend FFI::Library

      NAMES = %w[hdf5 hdf5_serial libhdf5.so.310 libhdf5.so.200 libhdf5.so.103 libhdf5_serial.so.310
                 libhdf5_serial.so.103 /opt/homebrew/lib/libhdf5.dylib /usr/local/lib/libhdf5.dylib].freeze
      # Funkcje HDF5 zwracające identyfikator albo wynik; ujemna wartość oznacza błąd.
      FUNCTIONS = {
        H5open: [[], :int], H5Eset_auto2: [%i[int64 pointer pointer], :int], H5Idec_ref: [[:int64], :int],
        H5Fcreate: [%i[string uint int64 int64], :int64], H5Fopen: [%i[string uint int64], :int64],
        H5Gcreate2: [%i[int64 string int64 int64 int64], :int64], H5Oopen: [%i[int64 string int64], :int64],
        H5Iget_type: [[:int64], :int], H5Lexists: [%i[int64 string int64], :int],
        H5Gget_num_objs: [%i[int64 pointer], :int],
        H5Gget_objname_by_idx: [%i[int64 uint64 pointer size_t], :ssize_t],
        H5Screate: [[:int], :int64], H5Screate_simple: [%i[int pointer pointer], :int64],
        H5Sget_simple_extent_ndims: [[:int64], :int],
        H5Sget_simple_extent_dims: [%i[int64 pointer pointer], :int],
        H5Dcreate2: [%i[int64 string int64 int64 int64 int64 int64], :int64], H5Dget_space: [[:int64], :int64],
        H5Dget_type: [[:int64], :int64], H5Dread: [%i[int64 int64 int64 int64 int64 pointer], :int],
        H5Dwrite: [%i[int64 int64 int64 int64 int64 pointer], :int],
        H5Dvlen_reclaim: [%i[int64 int64 int64 pointer], :int],
        H5Pcreate: [[:int64], :int64], H5Pset_chunk: [%i[int64 int pointer], :int],
        H5Tget_class: [[:int64], :int], H5Tget_size: [[:int64], :size_t], H5Tget_sign: [[:int64], :int],
        H5Tis_variable_str: [[:int64], :int], H5Tcopy: [[:int64], :int64], H5Tset_size: [%i[int64 size_t], :int],
        H5Tset_cset: [%i[int64 int], :int], H5Tenum_create: [[:int64], :int64],
        H5Tenum_insert: [%i[int64 string pointer], :int], H5Aget_num_attrs: [[:int64], :int],
        H5Aopen_by_idx: [%i[int64 string int int uint64 int64 int64], :int64],
        H5Aget_name: [%i[int64 size_t pointer], :ssize_t], H5Aget_space: [[:int64], :int64],
        H5Aget_type: [[:int64], :int64], H5Aread: [%i[int64 int64 pointer], :int],
        H5Acreate2: [%i[int64 string int64 int64 int64 int64], :int64], H5Awrite: [%i[int64 int64 pointer], :int]
      }.freeze

      class << self
        # Wczytuje bibliotekę przy pierwszym użyciu.
        def load!
          return self if @loaded

          ffi_lib(ENV['HDF5_LIB'] ? [ENV['HDF5_LIB']] : NAMES)
          FUNCTIONS.each { |name, (arguments, result)| attach_function(name, arguments, result) }
          check(:H5open)
          # Błędy zgłasza check, bez wypisywania stosu na stderr.
          check(:H5Eset_auto2, 0, nil, nil)
          @loaded = true
          self
        rescue LoadError => e
          raise Error, 'Minari datasets need the HDF5 library (Debian and Ubuntu: apt install libhdf5-dev, ' \
                       "macOS: brew install hdf5) or its path in HDF5_LIB. #{e.message}"
        end

        def check(name, *arguments)
          result = public_send(name, *arguments)
          return result unless result.negative?

          raise Error, "#{name} failed#{" for #{arguments.grep(String).join(', ')}" if arguments.any?(String)}"
        end

        # Identyfikator zapisany w zmiennej biblioteki, np. H5T_NATIVE_DOUBLE_g.
        def constant(name)
          load!
          (@constants ||= {})[name] ||= ffi_libraries.first.find_variable(name).read_int64
        end

        # Otwiera obiekt na czas bloku.
        def with(name, *arguments)
          id = check(name, *arguments)
          yield id
        ensure
          H5Idec_ref(id) if id
        end
      end
    end
    private_constant :HDF5Library
  end
end
