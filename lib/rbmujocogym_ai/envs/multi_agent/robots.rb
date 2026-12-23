# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Podziały robotów z MaMuJoCo: Robots.factorization('Ant', '4x2').
    #
    # @private
    module Robots
      # Nazwy stawów połączonych krawędzią, a potem podział na agentów dla każdej konfiguracji.
      CHEETAH_EDGES = %w[bfoot-bshin bshin-bthigh bthigh-fthigh fthigh-fshin fshin-ffoot].freeze
      CHEETAH_JOINTS = %w[bthigh bshin bfoot fthigh fshin ffoot].freeze
      ANT_PARTITIONS = { '2x4' => [%w[hip1 ankle1 hip2 ankle2], %w[hip3 ankle3 hip4 ankle4]],
                         '2x4d' => [%w[hip1 ankle1 hip4 ankle4], %w[hip2 ankle2 hip3 ankle3]],
                         '4x2' => [%w[hip1 ankle1], %w[hip2 ankle2], %w[hip3 ankle3], %w[hip4 ankle4]] }.freeze
      HUMANOID_JOINTS = {
        'abdomen_y' => [1, 2, 3], 'abdomen_z' => [1, 2, 3], 'abdomen_x' => [3, 4, 7], 'right_hip_x' => [4, 5],
        'right_hip_z' => [4, 5], 'right_hip_y' => [4, 5], 'right_knee' => [5, 6], 'left_hip_x' => [7, 8],
        'left_hip_z' => [7, 8], 'left_hip_y' => [7, 8], 'left_knee' => [8, 9], 'right_shoulder1' => [1, 10, 11],
        'right_shoulder2' => [1, 10, 11], 'right_elbow' => [11], 'left_shoulder1' => [1, 12, 13],
        'left_shoulder2' => [1, 12, 13], 'left_elbow' => [13]
      }.freeze
      ABDOMEN = 'abdomen_x-abdomen_y-abdomen_z'
      HUMANOID_EDGES = [ABDOMEN, 'left_elbow-left_shoulder1-left_shoulder2',
                        'right_elbow-right_shoulder1-right_shoulder2', 'left_knee-left_hip_x-left_hip_y-left_hip_z',
                        'right_knee-right_hip_x-right_hip_y-right_hip_z', "left_shoulder1-left_shoulder2-#{ABDOMEN}",
                        "right_shoulder1-right_shoulder2-#{ABDOMEN}", "#{ABDOMEN}-left_hip_x-left_hip_y-left_hip_z",
                        "#{ABDOMEN}-right_hip_x-right_hip_y-right_hip_z"].freeze
      PUSHER_JOINTS = %w[r_shoulder_pan_joint r_shoulder_lift_joint r_upper_arm_roll_joint r_elbow_flex_joint
                         r_forearm_roll_joint r_wrist_flex_joint r_wrist_roll_joint].freeze
      WALKER_JOINTS = %w[thigh_joint leg_joint foot_joint thigh_left_joint leg_left_joint foot_left_joint].freeze

      # Metoda, która tworzy podział robota.
      BUILDERS = {
        'Ant' => :ant, 'HalfCheetah' => :half_cheetah, 'Hopper' => :hopper, 'Humanoid' => :humanoid,
        'HumanoidStandup' => :humanoid, 'Reacher' => :reacher, 'Pusher' => :pusher, 'Swimmer' => :swimmer,
        'Walker2d' => :walker, 'CoupledHalfCheetah' => :coupled_half_cheetah,
        'ManySegmentSwimmer' => :many_segment_swimmer, 'ManySegmentAnt' => :many_segment_ant
      }.freeze

      module_function

      def factorization(scenario, partitioning)
        builder = BUILDERS.fetch(scenario) { raise ArgumentError, "#{scenario} has no agent factorization" }
        send(builder, partitioning)
      end

      # Liczba agentów i segmentów na agenta z zapisu "2x3".
      def segments(partitioning)
        match = /\A([1-9]\d*)x([1-9]\d*)\z/.match(partitioning.to_s)
        raise ArgumentError, "Expected agent_conf like 2x3, got #{partitioning.inspect}" unless match

        match.captures.map(&:to_i)
      end

      def ant(partitioning)
        # Numery akcji i część ciała, od której zaczyna się każda noga.
        joints = [[2, 2], [4, 5], [6, 8], [0, 11]].each_with_index.flat_map do |(action, leg), index|
          ant_leg("hip#{index + 1}", "ankle#{index + 1}", (2 * index) - 8, action, [1, leg])
        end
        build(joints, ANT_PARTITIONS, partitioning, [torso],
              %w[ankle1-hip1 ankle2-hip2 ankle3-hip3 ankle4-hip4 hip1-hip2-hip3-hip4])
      end

      def ant_leg(hip, ankle, index, action, bodies)
        leg = bodies.last
        [Node.joint(hip, index, action, bodies: bodies),
         Node.joint(ankle, index + 1, action + 1, bodies: [leg, leg + 1, leg + 2])]
      end

      # Wysokość, obrót i prędkości tułowia ze swobodnym stawem.
      def torso = Node.global('root', qpos: [*2..6], qvel: [*0..5])

      # Tułów, który porusza się w płaszczyźnie. Położenie poziome jest ukryte.
      def planar_root(suffix = '', offset = 0)
        [Node.global("root_x#{suffix}", qpos: [], qvel: [offset]),
         Node.global("root_z#{suffix}", qpos: [offset + 1], qvel: [offset + 1]),
         Node.global("root_y#{suffix}", qpos: [offset + 2], qvel: [offset + 2])]
      end

      def half_cheetah(partitioning)
        partitions = { '2x3' => CHEETAH_JOINTS.each_slice(3).to_a, '6x1' => CHEETAH_JOINTS.zip }
        build(chain(CHEETAH_JOINTS), partitions, partitioning, planar_root, CHEETAH_EDGES)
      end

      def hopper(partitioning)
        names = %w[thigh_joint leg_joint foot_joint]
        build(chain(names), { '3x1' => names.zip }, partitioning, planar_root,
              %w[foot_joint-leg_joint leg_joint-thigh_joint])
      end

      def walker(partitioning)
        build(chain(WALKER_JOINTS), { '2x3' => WALKER_JOINTS.each_slice(3).to_a }, partitioning, planar_root,
              %w[foot_joint-leg_joint leg_joint-thigh_joint foot_left_joint-leg_left_joint
                 leg_left_joint-thigh_left_joint thigh_joint-thigh_left_joint])
      end

      def humanoid(partitioning)
        joints = HUMANOID_JOINTS.each_with_index.map do |(name, bodies), index|
          Node.joint(name, index - HUMANOID_JOINTS.size, index, bodies: bodies)
        end
        # Góra i dół ciała.
        upper = %w[abdomen_x abdomen_y abdomen_z right_shoulder1 right_shoulder2 right_elbow left_shoulder1
                   left_shoulder2 left_elbow]
        lower = %w[right_hip_x right_hip_y right_hip_z right_knee left_hip_x left_hip_y left_hip_z left_knee]
        build(joints, { '9|8' => [upper, lower] }, partitioning, [torso], HUMANOID_EDGES)
      end

      def reacher(partitioning)
        distance = lambda do |simulation|
          Vec.sub(simulation.body_xpos('fingertip'), simulation.body_xpos('target'))
        end
        joints = [Node.joint('joint0', 0, 0, bodies: [1, 2], qpos: circle(0)),
                  Node.joint('joint1', 1, 1, bodies: [2, 3], qpos: circle(1), fingertip_dist: distance)]
        target = [Node.global('target_x', qpos: [2], qvel: []), Node.global('target_y', qpos: [3], qvel: [])]
        build(joints, { '2x1' => [%w[joint0], %w[joint1]] }, partitioning, target, %w[joint0-joint1])
      end

      # Sinus i cosinus kąta.
      def circle(index) = ->(simulation) { [Math.sin(simulation.qpos[index]), Math.cos(simulation.qpos[index])] }

      def pusher(partitioning)
        joints = PUSHER_JOINTS.each_with_index.map { |name, index| Node.joint(name, index, index) }
        # Bark, łokieć i nadgarstek.
        partitions = { '3p' => [PUSHER_JOINTS[0, 3], PUSHER_JOINTS[3, 1], PUSHER_JOINTS[4, 3]] }
        bodies = %w[tips_arm object goal].map do |name|
          Node.global(name, qpos: ->(simulation) { simulation.body_xpos(name) }, qvel: [])
        end
        build(joints, partitions, partitioning, bodies, PUSHER_JOINTS.each_cons(2).map { |pair| pair.join('-') })
      end

      def swimmer(partitioning)
        # Każdy staw widzi też prędkość tułowia w jednej osi.
        joints = [Node.joint('rot2', -2, 0, qvel: [0, 3]), Node.joint('rot3', -1, 1, qvel: [1, 4])]
        build(joints, { '2x1' => [%w[rot2], %w[rot3]] }, partitioning,
              [Node.global('free_body_rot', qpos: [2], qvel: [2])], %w[rot2-rot3])
      end

      def coupled_half_cheetah(partitioning)
        tendon = { ten_J: CoupledHalfCheetahEnv::TENDON_JACOBIAN, ten_length: [0], ten_velocity: [0] }
        joints = [0, 1].flat_map do |cheetah|
          CHEETAH_JOINTS.each_with_index.map do |name, index|
            sources = name == 'bthigh' ? tendon : {}
            Node.joint("#{name}#{cheetah}", (9 * cheetah) + 3 + index, (6 * cheetah) + index, **sources)
          end
        end
        globals = [0, 1].flat_map { |cheetah| planar_root(cheetah, 9 * cheetah).values_at(0, 2, 1) }
        edges = CHEETAH_EDGES.product([0, 1]).map { |edge, cheetah| edge.gsub(/\w+/) { |name| "#{name}#{cheetah}" } }
        build(joints, { '1p1' => joints.map(&:label).each_slice(6).to_a }, partitioning, globals, edges)
      end

      def many_segment_swimmer(partitioning)
        agents, size = segments(partitioning)
        count = agents * size
        joints = Array.new(count) { |index| Node.joint("rot#{index}", index - count, index) }
        Factorization.new(agents: joints.each_slice(size).to_a, edges: joints.each_cons(2).to_a, globals: [])
      end

      def many_segment_ant(partitioning)
        agents, size = segments(partitioning)
        parts = Array.new(agents * size) { |segment| ant_segment(segment, agents * size) }
        edges = parts.flat_map { |hip1, ankle1, hip2, ankle2| [[ankle1, hip1], [ankle2, hip2], [hip1, hip2]] }
        edges += parts.each_cons(2).map { |pair| pair.flat_map { |nodes| nodes.values_at(0, 2) } }
        Factorization.new(agents: parts.each_slice(size).map { |nodes| nodes.flatten(1) }, edges: edges,
                          globals: [torso])
      end

      def ant_segment(segment, count)
        index = 4 * (segment - count)
        body = 7 * segment
        # Jak w oryginale, stawy hip1 i hip2 zamieniają się akcjami. Obie należą zawsze do tego samego agenta.
        ant_leg("hip1_#{segment}", "ankle1_#{segment}", index, (4 * segment) + 2, [body + 1, body + 2]) +
          ant_leg("hip2_#{segment}", "ankle2_#{segment}", index + 2, 4 * segment, [body + 1, body + 5])
      end

      # Ostatnie stawy modelu, sterowane kolejnymi akcjami.
      def chain(names) = names.each_with_index.map { |name, index| Node.joint(name, index - names.size, index) }

      def build(joints, partitions, partitioning, globals, edges)
        labels = partitions.fetch(partitioning) do
          raise ArgumentError, "Unknown agent_conf #{partitioning.inspect}, available: #{partitions.keys.join(', ')}"
        end
        nodes = joints.to_h { |node| [node.label, node] }
        Factorization.new(agents: labels.map { |agent| nodes.values_at(*agent) }, globals: globals,
                          edges: edges.map { |edge| nodes.fetch_values(*edge.split('-')) })
      end

      private_class_method(*(singleton_methods(false) - %i[factorization segments]))
    end
  end
end
