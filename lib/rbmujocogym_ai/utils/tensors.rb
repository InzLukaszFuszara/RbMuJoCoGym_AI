# frozen_string_literal: true

module RbMuJoCoGymAI
  # Zamiana tablic Ruby na tensory RbTorchAI i z powrotem.
  module Tensors
    T = RbTorchAI
    private_constant :T

    module_function

    # Tensor z płaskiej lub zagnieżdżonej tablicy; tensor zmienia najwyżej typ.
    def tensor(value, dtype: :float64)
      return value.to(dtype) if value.is_a?(T::Tensor)
      return vector(value, dtype) if value.is_a?(Array) && value.none?(Array)

      T.tensor(value, dtype: dtype)
    end

    # Jednowymiarowy tensor z tablicy liczb.
    def vector(values, dtype = :float64)
      return values if Thread.current[:rbmujocogym_ai_plain]

      T.from_bytes(values.pack('d*'), [values.size], :float64, dtype: dtype)
    end

    # Macierz z tablic liczb tej samej długości.
    def matrix(rows) = T.from_bytes(rows.flatten.pack('d*'), [rows.size, rows.first.size], :float64)

    # Wsad z tensorów, tablic liczb albo Hash z takimi wartościami. Nowy wymiar jest pierwszy.
    def stack(values)
      case values.first
      when Hash then values.first.to_h { |key, _| [key, stack(values.map { |value| value[key] })] }
      when Array then matrix(values)
      else T.stack(values, 0)
      end
    end

    # Tensor bool z tablicy wartości logicznych.
    def flags(values) = T.from_bytes(values.map { |value| value ? 1 : 0 }.pack('C*'), [values.size], :bool)

    # W bloku vector zwraca same tablice. VectorEnv składa z nich jeden wsad, zamiast tworzyć tensor dla każdego
    # środowiska z osobna. Ustawienie dotyczy tylko bieżącego Fiber; plain(false) przywraca tensory.
    def plain(enabled = true) # rubocop:disable Style/OptionalBooleanParameter
      previous = Thread.current[:rbmujocogym_ai_plain]
      Thread.current[:rbmujocogym_ai_plain] = enabled
      yield
    ensure
      Thread.current[:rbmujocogym_ai_plain] = previous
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
