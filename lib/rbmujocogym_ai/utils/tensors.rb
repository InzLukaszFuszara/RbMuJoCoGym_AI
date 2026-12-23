# frozen_string_literal: true

module RbMuJoCoGymAI
  # Zamiana tablic Ruby na tensory RbTorchAI i z powrotem.
  module Tensors
    T = RbTorchAI

    module_function

    # Tensor z płaskiej lub zagnieżdżonej tablicy; tensor zmienia najwyżej typ.
    def tensor(value, dtype: :float64)
      return value.to(dtype) if value.is_a?(T::Tensor)
      return vector(value, dtype) if value.is_a?(Array) && value.none?(Array)

      T.tensor(value, dtype: dtype)
    end

    # Jednowymiarowy tensor z tablicy liczb.
    def vector(values, dtype = :float64)
      T.from_bytes(values.pack('d*'), [values.size], :float64, dtype: dtype)
    end

    # Płaska tablica liczb Float z tensora, tablicy lub liczby.
    def floats(value)
      case value
      when T::Tensor then value.detach.cpu.to_bytes(dtype: :float64).unpack('d*')
      when Array then value.flatten.map { |item| Float(item) }
      else [Float(value)]
      end
    end

    # Odległość euklidesowa w ostatnim wymiarze: Float dla dwóch pojedynczych wektorów, tensor dla wsadu.
    def distance(first, second)
      first, second = pair(first, second)
      return Vec.distance(first, second) if first.is_a?(Array)

      difference = first - second
      (difference * difference).sum([-1]).sqrt
    end

    # Dwa cele w tej samej postaci: tablice dla pojedynczych celów albo tensory float64 dla wsadu.
    def pair(first, second)
      shapes = [first, second].map { |value| shape(value) }
      raise ArgumentError, "Goal shapes differ: #{shapes.map(&:inspect).join(' and ')}" unless shapes.uniq.size == 1

      [first, second].map { |value| shapes.first.size == 1 ? floats(value) : tensor(value) }
    end

    # 1.0 lub 0.0 dla wartości logicznej, a dla tensora bool tensor float64.
    def number(condition)
      return condition ? 1.0 : 0.0 unless condition.is_a?(T::Tensor)

      condition.to(:float64)
    end

    def shape(value)
      return value.sizes if value.is_a?(T::Tensor)

      value.first.is_a?(Array) ? [value.size, value.first.size] : [value.size]
    end
    private_class_method :shape
  end
end
