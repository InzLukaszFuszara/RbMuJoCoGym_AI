# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Kulka na płaszczyźnie. Akcja to siła w osiach x i y, obserwacja to położenie i prędkość.
    class PointEnv < MujocoEnv
      MAX_SPEED = 5.0
      private_constant :MAX_SPEED

      def initialize(model_path: RbMuJoCoGymAI.asset('point', 'point.xml'))
        super(model_path, frame_skip: 1, observation_size: 4)
      end

      # Akcja to siła na kulkę. Prędkość jest ograniczona do 5 m/s.
      def advance(action)
        action = Vec.clip(action_values(action), -1.0, 1.0)
        set_state(simulation.qpos.to_a, Vec.clip(simulation.qvel.to_a, -MAX_SPEED, MAX_SPEED))
        simulate(action)
        [0.0, false, false, {}]
      end
    end

    # Kulka w labiryncie z polami o boku 1 m.
    class PointMazeEnv < MazeEnv
      def initialize(maze_map: Maps::U_MAZE, **options)
        super(agent_path: RbMuJoCoGymAI.asset('point', 'point.xml'), maze_map: maze_map, scale: 1.0, height: 0.4,
              **options) { |path| PointEnv.new(model_path: path) }
      end

      private

      # Większy labirynt jest widoczny w całości z większej odległości.
      def default_camera = { distance: maze.map.size > 8 ? 12.5 : 8.8 }
    end
  end
end
