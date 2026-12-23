# frozen_string_literal: true

module RbMuJoCoGymAI
  module Datasets
    # Plik HDF5 jako drzewo grup, tablic i atrybutów.
    #
    # Tablice liczb są tensorami, tablice napisów tablicami String, a grupy Hash z kluczami String.
    #
    # @private
    class HDF5
      include HDF5Types

      LIBRARY = HDF5Library
      private_constant :LIBRARY

      ALL = 0
      GROUP = 2

      # Otwiera plik; mode: :read albo :write (nowy plik). Plik zamyka się po bloku.
      def self.open(path, mode = :read, &block)
        LIBRARY.load!
        arguments = { read: [:H5Fopen, path, 0, DEFAULT], write: [:H5Fcreate, path, 2, DEFAULT, DEFAULT] }
        LIBRARY.with(*arguments.fetch(mode)) { |id| new(id).group('/', &block) }
      end

      def initialize(id)
        @id = id
      end

      # Nazwy elementów grupy.
      def keys
        count = FFI::MemoryPointer.new(:uint64)
        LIBRARY.check(:H5Gget_num_objs, @id, count)
        Array.new(count.read_uint64) do |index|
          name { |buffer, size| LIBRARY.check(:H5Gget_objname_by_idx, @id, index, buffer, size) }
        end
      end

      # Czy grupa ma element o podanej nazwie (bez ukośników).
      def key?(name) = LIBRARY.check(:H5Lexists, @id, name, DEFAULT).positive?

      # Zawartość elementu: grupa razem z podgrupami jako Hash.
      def read(name)
        LIBRARY.with(:H5Oopen, @id, name, DEFAULT) do |id|
          next read_dataset(id) unless LIBRARY.check(:H5Iget_type, id) == GROUP

          group = HDF5.new(id)
          group.keys.to_h { |key| [key, group.read(key)] }
        end
      end

      # Otwiera grupę na czas bloku.
      def group(name, create: false)
        arguments = create ? [:H5Gcreate2, @id, name, DEFAULT, DEFAULT, DEFAULT] : [:H5Oopen, @id, name, DEFAULT]
        LIBRARY.with(*arguments) { |id| yield HDF5.new(id) }
      end

      # Zapisuje tensor lub tablicę, a Hash jako grupę.
      def write(name, value)
        if value.is_a?(Hash)
          return group(name, create: true) { |node| value.each { |key, item| node.write(key.to_s, item) } }
        end

        values = HDF5Values.of(value)
        with_type(values.kind) do |type|
          with_growing_space(values.shape) do |space, layout|
            LIBRARY.with(:H5Dcreate2, @id, name, type, space, DEFAULT, layout, DEFAULT) do |id|
              next if values.shape.include?(0)

              with_memory(values) { |memory| LIBRARY.check(:H5Dwrite, id, type, ALL, ALL, DEFAULT, memory) }
            end
          end
        end
      end

      # Atrybuty jako Hash: liczby, wartości logiczne, napisy i tablice.
      def attributes
        Array.new(LIBRARY.check(:H5Aget_num_attrs, @id)) do |index|
          LIBRARY.with(:H5Aopen_by_idx, @id, '.', 0, 0, index, DEFAULT, DEFAULT) do |id|
            [name { |buffer, size| LIBRARY.check(:H5Aget_name, id, size, buffer) }, read_attribute(id)]
          end
        end.to_h
      end

      def write_attribute(name, value)
        values = HDF5Values.of(value)
        with_type(values.kind) do |type|
          with_space(values.shape) do |space|
            LIBRARY.with(:H5Acreate2, @id, name, type, space, DEFAULT, DEFAULT) do |id|
              with_memory(values) { |memory| LIBRARY.check(:H5Awrite, id, type, memory) }
            end
          end
        end
      end

      private

      # Blok zwraca długość nazwy i zapisuje ją do bufora, jeśli go dostanie.
      def name
        size = yield(nil, 0) + 1
        buffer = FFI::MemoryPointer.new(:char, size)
        yield(buffer, size)
        buffer.read_string.force_encoding(Encoding::UTF_8)
      end

      def read_dataset(id)
        values = read_values(id, :H5Dget_space, :H5Dget_type) do |type, memory|
          LIBRARY.check(:H5Dread, id, type, ALL, ALL, DEFAULT, memory)
        end
        values.to_tensor
      end

      def read_attribute(id)
        read_values(id, :H5Aget_space, :H5Aget_type) { |type, memory| LIBRARY.check(:H5Aread, id, type, memory) }
          .to_ruby
      end

      def read_values(id, get_space, get_type)
        LIBRARY.with(get_space, id) do |space|
          shape = dimensions(space)
          LIBRARY.with(get_type, id) do |type|
            kind = kind_of(type)
            next read_strings(type, space, shape) { |memory| yield type, memory } if kind == :string

            memory = FFI::MemoryPointer.new(:uint8, [HDF5Values.bytes(kind, shape), 1].max)
            yield(kind == :bool ? type : native(kind), memory) unless shape.include?(0)
            HDF5Values.new(kind, shape, memory.read_bytes(HDF5Values.bytes(kind, shape)))
          end
        end
      end

      def dimensions(space)
        count = LIBRARY.check(:H5Sget_simple_extent_ndims, space)
        return [] if count.zero?

        sizes = FFI::MemoryPointer.new(:uint64, count)
        LIBRARY.check(:H5Sget_simple_extent_dims, space, sizes, nil)
        sizes.read_array_of_uint64(count)
      end

      def read_strings(type, space, shape)
        count = shape.reduce(1, :*)
        size = LIBRARY.H5Tget_size(type)
        variable = LIBRARY.check(:H5Tis_variable_str, type).positive?
        memory = FFI::MemoryPointer.new(:uint8, [count * size, 1].max)
        yield memory unless count.zero?
        values = Array.new(count) { |index| read_string(memory + (index * size), size, variable) }
        LIBRARY.check(:H5Dvlen_reclaim, type, space, DEFAULT, memory) if variable && count.positive?
        HDF5Values.new(:string, shape, values)
      end

      def read_string(pointer, size, variable)
        pointer = pointer.read_pointer if variable
        text = if pointer.null? then +''
               elsif variable then pointer.read_string
               else pointer.read_bytes(size).sub(/\0.*\z/mn, '')
               end
        text.force_encoding(Encoding::UTF_8)
      end
    end
  end
end
