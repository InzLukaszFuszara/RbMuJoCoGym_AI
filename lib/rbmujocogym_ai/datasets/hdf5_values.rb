# frozen_string_literal: true

module RbMuJoCoGymAI
  module Datasets
    # Wartości w postaci, w której HDF5 je zapisuje: rodzaj elementu, kształt i bajty (dla napisów tablica String).
    HDF5Values = Struct.new(:kind, :shape, :data) do
      # Tensor, tablica napisów albo napis.
      def to_tensor
        return shape.empty? ? data.first : data if kind == :string
        return RbTorchAI.zeros(shape, dtype: kind) if shape.include?(0)

        RbTorchAI.from_bytes(data, shape, kind)
      end

      # Liczba, wartość logiczna, napis albo (zagnieżdżona) tablica takich wartości.
      def to_ruby
        values = kind == :string ? data : data.unpack("#{self.class::TYPES.fetch(kind).last}*")
        values = values.map(&:positive?) if kind == :bool
        return values.first if shape.empty?

        shape.drop(1).reverse.inject(values) { |items, size| items.each_slice(size).to_a }
      end
    end

    # Rodzaje elementów i budowanie wartości.
    #
    # @private
    class HDF5Values
      # Nazwa typu w bibliotece, rozmiar elementu i znak dla String#unpack.
      TYPES = { float64: ['DOUBLE', 8, 'd'], float32: ['FLOAT', 4, 'f'], int64: ['INT64', 8, 'q'],
                uint64: ['UINT64', 8, 'Q'], int32: ['INT32', 4, 'l'], uint32: ['UINT32', 4, 'L'],
                int16: ['INT16', 2, 's'], uint16: ['UINT16', 2, 'S'], int8: ['INT8', 1, 'c'],
                uint8: ['UINT8', 1, 'C'], bool: ['INT8', 1, 'c'] }.freeze

      class << self
        # value: tensor, tablica (także zagnieżdżona) albo pojedyncza wartość.
        def of(value)
          return new(kind_of_tensor(value), value.sizes, value.detach.cpu.contiguous.to_bytes) if tensor?(value)

          values = value.is_a?(Array) ? value.flatten : [value]
          kind = kind_of(values)
          return new(kind, shape_of(value), values.map(&:to_s)) if kind == :string

          values = values.map { |item| item ? 1 : 0 } if kind == :bool
          new(kind, shape_of(value), values.pack("#{TYPES.fetch(kind).last}*"))
        end

        def bytes(kind, shape) = shape.reduce(1, :*) * TYPES.fetch(kind)[1]

        private

        def tensor?(value) = value.is_a?(RbTorchAI::Tensor)

        def kind_of_tensor(value)
          return value.dtype if TYPES.key?(value.dtype)

          raise FormatError, "Tensors of type #{value.dtype} cannot be saved"
        end

        def shape_of(value)
          return [] unless value.is_a?(Array)

          shapes = value.map { |item| shape_of(item) }.uniq
          raise FormatError, 'Arrays with rows of different sizes cannot be saved' if shapes.size > 1

          [value.size, *shapes.first]
        end

        def kind_of(values)
          case values
          in [] then :float64
          in [true | false, *] if values.all? { |item| [true, false].include?(item) } then :bool
          in [String | Symbol, *] if values.all? { |item| item.is_a?(String) || item.is_a?(Symbol) } then :string
          in [Numeric, *] if values.all?(Numeric) then number_kind(values)
          else raise FormatError, "Cannot save #{values.map(&:class).uniq.join(' and ')}"
          end
        end

        # Ziarna losowane przez Minari mają 64 bity bez znaku.
        def number_kind(values)
          return :float64 unless values.all?(Integer)

          values.max >= 2**63 ? :uint64 : :int64
        end
      end
    end
  end
end
