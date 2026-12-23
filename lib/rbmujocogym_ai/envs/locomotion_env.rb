# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Wspólna część środowisk Gymnasium, w których robot ma się przemieszczać: Ant, HalfCheetah, Hopper itd.
    #
    # Podklasa podaje:
    # * layout – z jakich wielkości MuJoCo i których ich elementów składa się obserwacja,
    # * position – położenie, z którego wynika prędkość ruchu,
    # * rewards(action, speed) – Hash składników nagrody, której wartością jest ich suma.
    class LocomotionEnv < MujocoEnv
      # velocity_noise: rozkład szumu prędkości po resecie, :uniform albo :normal.
      def initialize(model_path, frame_skip:, reset_noise_scale:, velocity_noise: :uniform)
        super(model_path, frame_skip: frame_skip)
        @reset_noise_scale = reset_noise_scale
        @velocity_noise = velocity_noise
        self.observation_size = observation_values.size
      end

      # Liczy prędkość tułowia, nagrodę jako sumę składników i warunek upadku.
      def advance(action)
        action = action_values(action)
        before = position
        simulate(action)
        velocity = Vec.scale(Vec.sub(position, before), 1.0 / dt)
        parts = rewards(action, velocity.first)
        info = reset_info.merge(%i[x_velocity y_velocity].zip(velocity).to_h.compact, parts)
        [parts.values.sum, terminated?, false, info]
      end

      # Składniki obserwacji: { nazwa pola mjData => zakres albo tablica indeksów }.
      def layout = { qpos: (hidden_positions..), qvel: (0..) }

      # Wartości wszystkich kategorii z `layout`, po kolei.
      def observation_values = layout.flat_map { |category, indices| pick(category, indices) }

      # Wielkość z symulacji w postaci, w jakiej trafia do obserwacji, np. po ograniczeniu zakresu.
      def category_values(category) = simulation.values(category)

      private

      def pick(category, indices) = Vec.pick(category_values(category), indices)

      # Liczba początkowych położeń, których nie ma w obserwacji.
      def hidden_positions = 0
      def position = [simulation.qpos[0]]
      def terminated? = false
      def reset_info = { x_position: simulation.qpos[0] }

      def reset_model
        noise = @reset_noise_scale
        positions = np_random.uniform(-noise, noise, size: init_qpos.size)
        size = init_qvel.size
        velocities = if @velocity_noise == :normal
                       np_random.normal(0.0, noise, size: size)
                     else
                       np_random.uniform(-noise, noise, size: size)
                     end
        set_state(Vec.add(init_qpos, positions), Vec.add(init_qvel, velocities))
      end

      # Położenie w płaszczyźnie i odległość od środka układu.
      def plane_info
        x, y = simulation.qpos.first(2)
        { x_position: x, y_position: y, distance_from_origin: Math.hypot(x, y) }
      end

      def height_info(index) = { z_distance_from_origin: simulation.qpos[index] - init_qpos[index] }
    end
  end
end
