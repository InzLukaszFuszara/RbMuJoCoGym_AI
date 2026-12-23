# frozen_string_literal: true

module RbMuJoCoGymAI
  # Tablica liczb double w pamięci MuJoCo. Ma te same metody co MuJoCo::ArrayView, ale czyta i zapisuje całe zakresy
  # jednym wywołaniem, więc jest kilka razy szybsza.
  #
  # @private
  class DoubleView
    include Enumerable

    BYTES = 8

    attr_reader :size, :columns

    # owner: obiekt, do którego należy pamięć; istnieje co najmniej tak długo jak widok.
    def initialize(pointer, size, columns: 1, owner: nil)
      @pointer = pointer
      @size = size
      @columns = columns
      @owner = owner
    end

    # Widok pola z rb_mujoco.
    def self.wrap(view) = new(view.to_ptr, view.size, columns: view.columns, owner: view)

    # Liczba o podanym indeksie albo tablica count liczb od niego.
    def [](index, count = nil)
      return @pointer.get_double(position(index) * BYTES) unless count
      return [] if count.zero?

      check_range(index, count)
      @pointer.get_array_of_double(index * BYTES, count)
    end

    def []=(index, value)
      @pointer.put_double(position(index) * BYTES, value)
    end

    def to_a = self[0, size]

    def each(&block)
      return enum_for { size } unless block

      to_a.each(&block)
      self
    end

    def first(count = nil) = count ? self[0, [count, size].min] : to_a.first

    # Zapisuje liczby od początku tablicy.
    def replace(values)
      values = values.to_a
      raise IndexError, "#{values.size} values do not fit in #{size}" if values.size > size

      @pointer.put_array_of_double(0, values) unless values.empty?
      self
    end

    # Wiersz macierzy jako widok.
    def row(index)
      check_range(index * columns, columns)
      self.class.new(@pointer + (index * columns * BYTES), columns, owner: @owner)
    end

    # Wiersz macierzy jako tablica.
    def row_values(index) = self[index * columns, columns]

    def ==(other) = other.respond_to?(:to_a) && to_a == other.to_a
    def to_ptr = @pointer
    def inspect = "#<#{self.class}[#{size}] #{first(8).inspect}>"

    private

    def position(index)
      index += size if index.negative?
      return index if index >= 0 && index < size

      raise IndexError, "Index #{index} outside of an array of #{size}"
    end

    def check_range(start, count)
      return if start >= 0 && count >= 0 && start + count <= size

      raise IndexError, "Range #{start}, #{count} outside of an array of #{size}"
    end
  end
end
