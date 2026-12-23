# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Mrówka w labiryncie z polami o boku 4 m. Jej położenie x i y jest tylko w :achieved_goal.
    class AntMazeEnv < MazeEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 4.0 }.freeze

      def initialize(maze_map: Maps::U_MAZE, **options)
        super(agent_path: RbMuJoCoGymAI.asset('ant', 'ant.xml'), maze_map: maze_map, scale: 4.0, height: 0.5,
              **options) { |path| AntEnv.new(model_path: path, exclude_position: false, reset_noise_scale: 0.0) }
      end

      private

      def hidden_values = 2
    end
  end
end
