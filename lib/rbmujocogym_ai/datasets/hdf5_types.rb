# frozen_string_literal: true

module RbMuJoCoGymAI
  module Datasets
    # Typy, rozmiary i pamięć, których wymagają funkcje libhdf5 przy odczycie i zapisie wartości HDF5Values.
    #
    # @private
    module HDF5Types
      LIBRARY = HDF5Library
      private_constant :LIBRARY

      DEFAULT = 0
      CLASSES = { 0 => :integer, 1 => :float, 3 => :string, 8 => :enum }.freeze
      SCALAR = 0
      VARIABLE = (2**(8 * FFI.type_size(:size_t))) - 1
      UTF8 = 1

      private

      def kind_of(type)
        bits = LIBRARY.H5Tget_size(type) * 8
        case CLASSES[LIBRARY.check(:H5Tget_class, type)]
        when :string then :string
        when :enum then :bool
        when :float then bits == 64 ? :float64 : :float32
        when :integer then :"#{'u' if LIBRARY.H5Tget_sign(type).zero?}int#{bits}"
        else raise FormatError, 'Unsupported HDF5 type, only numbers, booleans and strings can be read'
        end
      end

      def native(kind) = LIBRARY.constant("H5T_NATIVE_#{HDF5Values::TYPES.fetch(kind).first}_g")

      # Typ HDF5 na czas bloku. Wartości logiczne zapisujemy tak jak h5py: jako wyliczenie FALSE, TRUE.
      def with_type(kind, &)
        case kind
        when :string then with_string_type(&)
        when :bool then with_boolean_type(&)
        else yield native(kind)
        end
      end

      def with_string_type
        LIBRARY.with(:H5Tcopy, LIBRARY.constant('H5T_C_S1_g')) do |type|
          LIBRARY.check(:H5Tset_size, type, VARIABLE)
          LIBRARY.check(:H5Tset_cset, type, UTF8)
          yield type
        end
      end

      def with_boolean_type
        LIBRARY.with(:H5Tenum_create, native(:int8)) do |type|
          %w[FALSE TRUE].each_with_index do |name, value|
            LIBRARY.check(:H5Tenum_insert, type, name, FFI::MemoryPointer.new(:int8).write_int8(value))
          end
          yield type
        end
      end

      def with_space(shape, limits = nil, &)
        return LIBRARY.with(:H5Screate, SCALAR, &) if shape.empty?

        LIBRARY.with(:H5Screate_simple, shape.size, sizes(shape), limits && sizes(limits), &)
      end

      # Pierwszy wymiar może później rosnąć, tak jak w plikach Minari.
      def with_growing_space(shape)
        return with_space(shape) { |space| yield space, DEFAULT } if shape.empty?

        with_space(shape, [-1, *shape.drop(1)]) do |space|
          LIBRARY.with(:H5Pcreate, LIBRARY.constant('H5P_CLS_DATASET_CREATE_ID_g')) do |layout|
            LIBRARY.check(:H5Pset_chunk, layout, shape.size, sizes(shape.map { |size| [size, 1].max }))
            yield space, layout
          end
        end
      end

      def sizes(values) = FFI::MemoryPointer.new(:int64, values.size).write_array_of_int64(values)

      # Pamięć z wartościami, ważna w czasie bloku.
      def with_memory(values)
        return yield FFI::MemoryPointer.new(:uint8, values.data.bytesize).put_bytes(0, values.data) \
          unless values.kind == :string

        strings = values.data.map { |text| FFI::MemoryPointer.from_string(text.encode(Encoding::UTF_8)) }
        yield FFI::MemoryPointer.new(:pointer, strings.size).write_array_of_pointer(strings)
      end
    end
    private_constant :HDF5Types
  end
end
