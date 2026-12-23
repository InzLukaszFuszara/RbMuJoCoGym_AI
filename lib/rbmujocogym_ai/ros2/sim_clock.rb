# frozen_string_literal: true

module RbMuJoCoGymAI
  module Ros2
    # Czas symulacji, który węzeł publikuje w temacie /clock (rosgraph_msgs/msg/Clock). Korzystają z niego węzły
    # z parametrem use_sim_time.
    #
    # Czas biegnie dalej także po reset, bo cofnięcie zegara zakłóca timery i bufory tf2 w innych węzłach.
    #
    # @private
    class SimClock
      TYPE = 'rosgraph_msgs/msg/Clock'
      SECOND = 1_000_000_000

      # step: czas jednego kroku środowiska w sekundach.
      def initialize(node, step:)
        @publisher = node.create_publisher(TYPE, '/clock', 10)
        @step = (step * SECOND).round
        @nanoseconds = 0
      end

      # Przesuwa czas o jeden krok i publikuje go.
      def advance
        @nanoseconds += @step
        @publisher.publish(@publisher.message_type.new(clock: stamp))
      end

      # Bieżący czas jako pola builtin_interfaces/msg/Time.
      def stamp
        seconds, nanoseconds = @nanoseconds.divmod(SECOND)
        { sec: seconds, nanosec: nanoseconds }
      end
    end
  end
end
