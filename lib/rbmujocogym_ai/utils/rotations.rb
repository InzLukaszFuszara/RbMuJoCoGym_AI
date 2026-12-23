# frozen_string_literal: true

module RbMuJoCoGymAI
  # Obroty w trzech zapisach: kąty Eulera (XYZ), macierz 3x3 i kwaternion (w, x, y, z).
  #
  # Funkcje przyjmują jeden obrót jako tablicę liczb i zwracają wtedy tablicę, co jest najszybsze. Przyjmują też tensory
  # z dowolną liczbą wymiarów wsadu i zwracają wtedy tensory float64. Konwencje są takie jak
  # w gymnasium_robotics.utils.rotations.
  module Rotations
    T = RbTorchAI
    EPS = Float::EPSILON * 4.0
    RIGHT_ANGLES = [0.0, Math::PI / 2, -Math::PI / 2, Math::PI].freeze
    private_constant :T, :EPS, :RIGHT_ANGLES

    # Działania, które dla liczb i tensorów mają inne nazwy.
    module Elementwise
      module_function

      # Sinus liczby albo tensora.
      def sin(value) = value.is_a?(Float) ? Math.sin(value) : value.sin

      # Cosinus liczby albo tensora.
      def cos(value) = value.is_a?(Float) ? Math.cos(value) : value.cos

      # Pierwiastek liczby albo tensora.
      def sqrt(value) = value.is_a?(Float) ? Math.sqrt(value) : value.sqrt

      # Kąt punktu (second, first), liczby albo tensory.
      def atan2(first, second) = first.is_a?(Float) ? Math.atan2(first, second) : T.atan2(first, second)

      # Wybór według warunku. Liczby zastępują tensory o jednej wartości.
      def where(condition, first, second)
        return condition ? first : second unless condition.is_a?(T::Tensor)

        first, second = [first, second].map do |item|
          item.is_a?(Float) ? T.full(condition.sizes, item, dtype: :float64) : item
        end
        T.where(condition, first, second)
      end
    end
    private_constant :Elementwise

    module_function

    # Kąty Eulera na macierz obrotu.
    def euler2mat(euler)
      x, y, z = components(euler, 3)
      si, sj, sk, ci, cj, ck = sines_and_cosines(-z, -y, -x)
      matrix([cj * ci, cj * si, -sj,
              (sj * ci * sk) - (si * ck), (sj * si * sk) + (ci * ck), cj * sk,
              (sj * ci * ck) + (si * sk), (sj * si * ck) - (ci * sk), cj * ck])
    end

    # Kąty Eulera na kwaternion.
    def euler2quat(euler)
      x, y, z = components(euler, 3)
      si, sj, sk, ci, cj, ck = sines_and_cosines(z / 2.0, -y / 2.0, x / 2.0)
      vector([(cj * ci * ck) + (sj * si * sk), (cj * ci * sk) - (sj * si * ck),
              -((cj * si * sk) + (sj * ci * ck)), (cj * si * ck) - (sj * ci * sk)])
    end

    # Macierz obrotu na kąty Eulera.
    def mat2euler(mat)
      m = matrix_components(mat)
      e = Elementwise
      cy = e.sqrt((m[8] * m[8]) + (m[5] * m[5]))
      regular = cy > EPS
      vector([e.where(regular, -e.atan2(m[5], m[8]), 0.0), -e.atan2(-m[2], cy),
              e.where(regular, -e.atan2(m[1], m[0]), -e.atan2(-m[3], m[4]))])
    end

    # Kwaternion o dodatniej części rzeczywistej, wyznaczony z wektora własnego (metoda Bar-Itzhacka).
    def mat2quat(mat)
      return Tensors.floats(mat2quat(Tensors.tensor(mat))) if mat.is_a?(Array)

      m = matrix_components(mat)
      lower = [[m[0] - m[4] - m[8]], [m[1] + m[3], m[4] - m[0] - m[8]], [m[2] + m[6], m[5] + m[7], m[8] - m[0] - m[4]],
               [m[7] - m[5], m[2] - m[6], m[3] - m[1], m[0] + m[4] + m[8]]]
      rows = Array.new(4) { |i| T.stack(Array.new(4) { |j| lower[[i, j].max][[i, j].min] }, -1) }
      _values, vectors = T.linalg_eigh(T.stack(rows, -2) / 3.0)
      x, y, z, w = vectors.select(-1, 3).unbind(-1)
      quat = T.stack([w, x, y, z], -1)
      T.where(w.unsqueeze(-1) >= 0, quat, -quat)
    end

    # Kwaternion na macierz obrotu.
    def quat2mat(quat)
      w, x, y, z = components(quat, 4)
      length = (w * w) + (x * x) + (y * y) + (z * z)
      valid = length > Float::EPSILON
      half = Elementwise.where(valid, length, 1.0) * 0.5
      elements = [1.0 - (((y * y) + (z * z)) / half), ((x * y) - (w * z)) / half, ((x * z) + (w * y)) / half,
                  ((x * y) + (w * z)) / half, 1.0 - (((x * x) + (z * z)) / half), ((y * z) - (w * x)) / half,
                  ((x * z) - (w * y)) / half, ((y * z) + (w * x)) / half, 1.0 - (((x * x) + (y * y)) / half)]
      # Kwaternion zerowy oznacza brak obrotu.
      matrix(elements.each_with_index.map { |item, i| Elementwise.where(valid, item, (i % 4).zero? ? 1.0 : 0.0) })
    end

    # Kwaternion na kąty Eulera.
    def quat2euler(quat) = mat2euler(quat2mat(quat))

    # Kwaternion obrotu odwrotnego.
    def quat_conjugate(quat)
      w, x, y, z = components(quat, 4)
      vector([w, -x, -y, -z])
    end

    # Złożenie dwóch obrotów.
    def quat_mul(first, second)
      w0, x0, y0, z0 = components(first, 4)
      w1, x1, y1, z1 = components(second, 4)
      vector([(w0 * w1) - (x0 * x1) - (y0 * y1) - (z0 * z1), (w0 * x1) + (x0 * w1) + (y0 * z1) - (z0 * y1),
              (w0 * y1) + (y0 * w1) + (z0 * x1) - (x0 * z1), (w0 * z1) + (z0 * w1) + (x0 * y1) - (y0 * x1)])
    end

    # Wektor obrócony przez kwaternion.
    def quat_rot_vec(quat, vector)
      x, y, z = components(vector, 3)
      pure = vector([x * 0.0, x, y, z])
      vector(components(quat_mul(quat, quat_mul(pure, quat_conjugate(quat))), 4).drop(1))
    end

    # Kwaternion (tablica) obrotu o kąt angle wokół osi axis.
    def angle_axis2quat(angle, axis)
      Vec.normalize([Math.cos(angle / 2.0), *Vec.scale(Vec.normalize(axis), Math.sin(angle / 2.0))])
    end

    # Oś (tablica) i kąt obrotu jednego kwaternionu.
    def quat2axisangle(quat)
      w, *vector = Tensors.floats(quat)
      sine = Vec.norm(vector)
      return [[0.0, 0.0, 1.0], 0.0] if sine <= 0.0001

      angle = 2.0 * Math.asin([sine, 1.0].min)
      [Vec.scale(vector, 1.0 / sine), w >= 0 ? angle : -angle]
    end

    # Różnica obrotów podanych jako kąty Eulera.
    def subtract_euler(first, second)
      quat2euler(quat_mul(euler2quat(first), quat_conjugate(euler2quat(second))))
    end

    # Kąty sprowadzone do przedziału od -pi do pi.
    def normalize_angles(angles)
      return angles.map { |angle| ((angle + Math::PI) % (2 * Math::PI)) - Math::PI } if angles.is_a?(Array)

      T.remainder(angles + Math::PI, 2 * Math::PI) - Math::PI
    end

    # 24 obroty, po których ściany sześcianu są równoległe do osi, jako kąty Eulera.
    def parallel_rotations
      @parallel_rotations ||= RIGHT_ANGLES.product(RIGHT_ANGLES, RIGHT_ANGLES).map do |euler|
        turns = mat2euler(euler2mat(euler)).map { |angle| (angle / (Math::PI / 2)).round }
        [0, 2].each { |index| turns[index] = 2 if turns[index] == -2 }
        turns.map { |turn| turn * (Math::PI / 2) }
      end.uniq.freeze
    end

    # Interpolacja sferyczna między dwoma kwaternionami podanymi jako tablice, najkrótszą drogą.
    def quat_slerp(first, second, fraction)
      first = Vec.normalize(first)
      second = Vec.normalize(second)
      cosine = Vec.dot(first, second)
      if cosine.negative?
        second = Vec.scale(second, -1.0)
        cosine = -cosine
      end
      angle = Math.acos([cosine, 1.0].min)
      return fraction >= 1.0 ? second : first if Math.sin(angle) < 1e-12

      weights = [(1.0 - fraction) * angle, fraction * angle].map { |part| Math.sin(part) / Math.sin(angle) }
      Vec.add(Vec.scale(first, weights[0]), Vec.scale(second, weights[1]))
    end

    # Liczby z tablicy albo tensory z ostatniego wymiaru.
    def components(value, size)
      count = value.is_a?(Array) ? value.size : value.sizes.last
      raise ArgumentError, "Expected #{size} elements in the last dimension, got #{count}" unless count == size

      value.is_a?(Array) ? value.map { |item| Float(item) } : value.to(:float64).unbind(-1)
    end
    private_class_method :components

    # Dziewięć elementów macierzy, wierszami.
    def matrix_components(mat)
      return components(mat.flatten, 9) if mat.is_a?(Array)
      return mat.to(:float64).flatten(-2, -1).unbind(-1) if mat.sizes.last(2) == [3, 3]

      raise ArgumentError, "Expected a 3x3 matrix, got shape #{mat.sizes.inspect}"
    end
    private_class_method :matrix_components

    def vector(items) = items.first.is_a?(Float) ? items : T.stack(items, -1)
    private_class_method :vector

    def matrix(items)
      items.first.is_a?(Float) ? items.each_slice(3).to_a : T.stack(items, -1).unflatten(-1, [3, 3])
    end
    private_class_method :matrix

    def sines_and_cosines(*angles)
      angles.map { |angle| Elementwise.sin(angle) } + angles.map { |angle| Elementwise.cos(angle) }
    end
    private_class_method :sines_and_cosines
  end
end
