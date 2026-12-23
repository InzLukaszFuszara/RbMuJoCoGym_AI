# frozen_string_literal: true

require 'zlib'

module RbMuJoCoGymAI
  # Obraz do tensora i pliku PNG.
  module Rendering
    # Obraz rysowany w pamięci i odczytany do tensorów.
    #
    # @private
    class Image
      attr_reader :view

      def initialize(simulation, options)
        @width = options.width
        @height = options.height
        global = simulation.model.vis.global
        global.offwidth = [global.offwidth, @width].max
        global.offheight = [global.offheight, @height].max
        @view = View.new(simulation, GLContext.create(@width, @height), framebuffer: MuJoCo::MJFB_OFFSCREEN,
                                                                        max_geom: options.max_geom)
        @viewport = View.viewport(@width, @height)
        @color = FFI::MemoryPointer.new(:uint8, @width * @height * 3)
        @depth = FFI::MemoryPointer.new(:float, @width * @height)
      end

      # Kolory to tensor uint8 [height, width, 3], a głębia to tensor float32 [height, width] z wartościami od 0
      # (najbliżej) do 1 (najdalej).
      def draw(data, mode)
        view.draw(data, @viewport)
        color = @color unless mode == 'depth_array'
        depth = @depth unless mode == 'rgb_array'
        MuJoCo.mjr_read_pixels(color, depth, @viewport, view.resources)
        images = []
        images << tensor(color, [@height, @width, 3], :uint8) if color
        images << tensor(depth, [@height, @width], :float32) if depth
        images.size == 1 ? images.first : images
      end

      def close = view.close

      private

      # OpenGL zapisuje wiersze od dołu.
      def tensor(memory, shape, type) = RbTorchAI.from_bytes(memory.read_bytes(memory.size), shape, type).flip([0])
    end

    # Zapisuje obraz z trybu rgb_array (tensor uint8 [height, width, 3]) do pliku PNG.
    def self.save_png(image, path)
      height, width, channels = image.sizes
      raise ArgumentError, "Expected a [height, width, 3] image, got #{image.sizes}" unless channels == 3

      pixels = image.cpu.contiguous.to_bytes(dtype: :uint8)
      # Każdy wiersz PNG zaczyna się od numeru filtra; 0 to brak filtra.
      rows = Array.new(height) { |row| "\0".b + pixels.byteslice(row * width * 3, width * 3) }.join
      chunks = { 'IHDR' => [width, height, 8, 2, 0, 0, 0].pack('NNC5'), 'IDAT' => Zlib.deflate(rows), 'IEND' => ''.b }
      body = chunks.map { |name, data| [data.bytesize, name, data, Zlib.crc32(name + data)].pack('Na4a*N') }
      File.binwrite(path, "\x89PNG\r\n\x1A\n".b + body.join)
    end
  end
end
