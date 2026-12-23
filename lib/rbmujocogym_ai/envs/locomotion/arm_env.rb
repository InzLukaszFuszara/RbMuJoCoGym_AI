# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Wspólna część Reacher i Pusher: ramię, które ma zbliżyć coś do celu.
    class ArmEnv < MujocoEnv
      # Szum prędkości po resecie. Cel i przedmiot zaczynają bez ruchu.
      VELOCITY_NOISE = 0.005

      # Nagroda to suma składników z `info`. Epizod kończy tylko limit kroków.
      def advance(action)
        action = action_values(action)
        simulate(action)
        parts = rewards(action)
        [parts.values.sum, false, false, parts]
      end

      # Wielkość z symulacji, z której korzystają obserwacje agentów.
      def category_values(category) = simulation.values(category)

      private

      def offset(first, second) = Vec.sub(simulation.body_xpos(first), simulation.body_xpos(second))

      # Losuje punkt, aż spełni warunek z bloku.
      def draw(low, high)
        loop do
          point = np_random.uniform(low, high)
          return point if yield Vec.norm(point)
        end
      end

      def start(positions, resting)
        velocities = Vec.add(init_qvel, np_random.uniform(-VELOCITY_NOISE, VELOCITY_NOISE, size: init_qvel.size))
        set_state(positions, velocities[0...-resting] + ([0.0] * resting))
      end
    end

    # Ramię o dwóch stawach sięga do losowego punktu. Odpowiednik Reacher-v5.
    class ReacherEnv < ArmEnv
      def initialize(model_path: RbMuJoCoGymAI.asset('mujoco', 'reacher.xml'), reward_dist_weight: 1.0,
                     reward_control_weight: 1.0)
        @weights = { dist: reward_dist_weight, ctrl: reward_control_weight }
        super(model_path, frame_skip: 2, observation_size: 10)
      end

      # Kąty jako cos i sin, cel, prędkości ramienia i odległość palca od celu.
      def observation_values
        first, second, *target = simulation.qpos.to_a
        [Math.cos(first), Math.cos(second), Math.sin(first), Math.sin(second), *target, *simulation.qvel.first(2),
         *offset('fingertip', 'target').first(2)]
      end

      private

      def rewards(action)
        { reward_dist: -@weights[:dist] * Vec.norm(offset('fingertip', 'target')),
          reward_ctrl: -@weights[:ctrl] * Vec.dot(action, action) }
      end

      def reset_model
        positions = Vec.add(np_random.uniform(-0.1, 0.1, size: init_qpos.size), init_qpos)
        start(positions[0...-2] + draw([-0.2, -0.2], [0.2, 0.2]) { |distance| distance < 0.2 }, 2)
      end
    end

    # Ramię o siedmiu stawach przesuwa walec do celu. Odpowiednik Pusher-v5.
    class PusherEnv < ArmEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 4.0 }.freeze

      def initialize(model_path: RbMuJoCoGymAI.asset('mujoco', 'pusher_v5.xml'), reward_near_weight: 0.5,
                     reward_dist_weight: 1.0, reward_control_weight: 0.1)
        @weights = { near: reward_near_weight, dist: reward_dist_weight, ctrl: reward_control_weight }
        super(model_path, frame_skip: 5, observation_size: 23)
      end

      # Położenia i prędkości ramienia oraz położenia palca, przedmiotu i celu.
      def observation_values
        bodies = %w[tips_arm object goal].flat_map { |name| simulation.body_xpos(name) }
        simulation.qpos.first(7) + simulation.qvel.first(7) + bodies
      end

      private

      def rewards(action)
        { reward_dist: -@weights[:dist] * Vec.norm(offset('object', 'goal')),
          reward_ctrl: -@weights[:ctrl] * Vec.dot(action, action),
          reward_near: -@weights[:near] * Vec.norm(offset('object', 'tips_arm')) }
      end

      def reset_model
        cylinder = draw([-0.3, -0.2], [0.0, 0.2]) { |distance| distance > 0.17 }
        start([*init_qpos[0...-4], *cylinder, 0.0, 0.0], 4)
      end
    end
  end
end
