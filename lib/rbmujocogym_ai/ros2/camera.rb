# frozen_string_literal: true

module RbMuJoCoGymAI
  module Ros2
    # Publikuje obraz środowiska w trybie render_mode z make:
    #
    # * ~/camera/image_raw (sensor_msgs/msg/Image) – kolory rgb8, dla rgb_array i rgbd_tuple,
    # * ~/camera/depth/image_raw (sensor_msgs/msg/Image) – odległość w metrach, 32FC1, dla depth_array i rgbd_tuple,
    # * ~/camera/camera_info (sensor_msgs/msg/CameraInfo) – ogniskowa i środek obrazu, wspólne dla obu.
    #
    # @private
    class Camera
      IMAGE = 'sensor_msgs/msg/Image'
      INFO = 'sensor_msgs/msg/CameraInfo'
      MODES = { 'rgb_array' => %i[color], 'depth_array' => %i[depth], 'rgbd_tuple' => %i[color depth] }.freeze
      TOPICS = { color: '~/camera/image_raw', depth: '~/camera/depth/image_raw' }.freeze

      # frame: nazwa układu współrzędnych kamery w nagłówku wiadomości.
      def initialize(node, env, frame: 'camera')
        @env = env
        @frame = frame
        @kinds = MODES.fetch(env.render_mode) do |mode|
          raise ArgumentError, "Camera needs render_mode #{MODES.keys.join(', ')}, got #{mode.inspect}"
        end
        @images = @kinds.to_h { |kind| [kind, node.create_publisher(IMAGE, TOPICS.fetch(kind), 10)] }
        @info = node.create_publisher(INFO, '~/camera/camera_info', 10)
      end

      # stamp: czas wiadomości (builtin_interfaces/msg/Time albo Hash).
      def publish(stamp)
        header = { stamp: stamp, frame_id: @frame }
        @info.publish(@info.message_type.new(header: header, **intrinsics))
        @kinds.zip([@env.render].flatten).each do |kind, image|
          publisher = @images.fetch(kind)
          publisher.publish(publisher.message_type.new(header: header, **send(kind, image)))
        end
      end

      private

      def color(image) = fields(image, 'rgb8', 3)
      def depth(image) = fields(meters(image), '32FC1', 4)

      def fields(image, encoding, pixel_bytes)
        height, width = image.sizes
        { height: height, width: width, encoding: encoding, is_bigendian: 0, step: width * pixel_bytes,
          data: image.contiguous.to_bytes.unpack('C*') }
      end

      # Bufor głębi OpenGL jest nieliniowy; granice widoku model podaje jako ułamki swojego rozmiaru.
      def meters(image)
        near, far = %i[znear zfar].map { |name| @env.model.vis.map.public_send(name) * @env.model.stat.extent }
        near / (1.0 - (image * (1.0 - (near / far))))
      end

      # Kamera otworkowa bez zniekształceń. Kąt widzenia MuJoCo dotyczy wysokości obrazu.
      def intrinsics
        width = @env.rendering.width
        height = @env.rendering.height
        focal = height / 2.0 / Math.tan(field_of_view * Math::PI / 360.0)
        x = width / 2.0
        y = height / 2.0
        { height: height, width: width, distortion_model: 'plumb_bob', d: [0.0] * 5,
          k: [focal, 0.0, x, 0.0, focal, y, 0.0, 0.0, 1.0], r: [1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0],
          p: [focal, 0.0, x, 0.0, 0.0, focal, y, 0.0, 0.0, 0.0, 1.0, 0.0] }
      end

      def field_of_view
        options = @env.rendering
        id = options.camera_name ? @env.simulation.id(:camera, options.camera_name) : options.camera_id
        id.nil? || id.negative? ? @env.model.vis.global.fovy : @env.model.cam_fovy[id]
      end
    end
  end
end
