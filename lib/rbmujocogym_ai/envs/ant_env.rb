# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Czworonożna mrówka, odpowiednik Ant-v5 z Gymnasium. Używają jej labirynty AntMaze.
    class AntEnv < MujocoEnv
      HEALTHY_HEIGHT = (0.2..1.0)
      CONTACT_FORCE = 1.0

      def initialize(model_path: RbMuJoCoGymAI.asset('ant', 'ant.xml'), forward_reward_weight: 1.0,
                     ctrl_cost_weight: 0.5, contact_cost_weight: 5e-4, healthy_reward: 1.0,
                     terminate_when_unhealthy: true, reset_noise_scale: 0.1, exclude_position: true)
        @weights = { forward: forward_reward_weight, ctrl: ctrl_cost_weight, contact: contact_cost_weight,
                     healthy: healthy_reward }
        @terminate_when_unhealthy = terminate_when_unhealthy
        @reset_noise_scale = reset_noise_scale
        @exclude_position = exclude_position
        super(model_path, frame_skip: 5)
        self.observation_size = observation_values.size
      end

      def step(action)
        action = action_values(action)
        before = torso
        simulate(action)
        velocity = Vec.scale(Vec.sub(torso, before), 1.0 / dt)
        parts = rewards(action, velocity.first)
        info = reset_info.merge(x_velocity: velocity[0], y_velocity: velocity[1], **parts)
        [observation, parts.values.sum, @terminate_when_unhealthy && !healthy?, false, info]
      end

      # Tułów jest na właściwej wysokości, a stan symulacji jest skończony.
      def healthy?
        state = simulation.qpos.to_a + simulation.qvel.to_a
        state.all?(&:finite?) && HEALTHY_HEIGHT.cover?(state[2])
      end

      # Położenie, prędkości i siły kontaktu wszystkich części ciała oprócz świata.
      def observation_values
        simulation.qpos.to_a.drop(@exclude_position ? 2 : 0) + simulation.qvel.to_a + contact_forces.drop(6)
      end

      private

      def torso = simulation.row(simulation.xpos, 1).first(2)

      def rewards(action, forward_velocity)
        { reward_forward: @weights[:forward] * forward_velocity,
          reward_ctrl: -@weights[:ctrl] * Vec.dot(action, action),
          reward_contact: -@weights[:contact] * Vec.dot(contact_forces, contact_forces),
          reward_survive: healthy? ? @weights[:healthy] : 0.0 }
      end

      def contact_forces = Vec.clip(simulation.cfrc_ext.to_a, -CONTACT_FORCE, CONTACT_FORCE)

      def reset_model
        noise = @reset_noise_scale
        positions = Vec.add(init_qpos, np_random.uniform(-noise, noise, size: init_qpos.size))
        set_state(positions, Vec.add(init_qvel, np_random.normal(0.0, noise, size: init_qvel.size)))
      end

      def reset_info
        x, y = simulation.qpos.first(2)
        { x_position: x, y_position: y, distance_from_origin: Math.hypot(x, y) }
      end
    end
  end
end
