# frozen_string_literal: true

require 'tempfile'

module RbMuJoCoGymAI
  module Envs
    # Modele węża i mrówki o dowolnej liczbie segmentów, tworzone z szablonów w assets/mamujoco.
    #
    # @private
    module SegmentModels
      SIDES = [['front_right_leg', 'aux_2', 'hip1', 'ankle1', 1], ['back_leg', 'aux2', 'hip2', 'ankle2', -1]].freeze

      module_function

      # Zapisuje model w pliku tymczasowym i podaje jego ścieżkę blokowi.
      def swimmer(segments, &)
        raise ArgumentError, "ManySegmentSwimmer needs at least 2 segments, got #{segments}" if segments < 2

        body = (1...segments).map { |index| swimmer_segment(index, last: index == segments - 1) }.join
        load('many_segment_swimmer', body + ('</body>' * (segments - 1)), Array.new(segments) { |i| "rot#{i}" }, &)
      end

      def ant(segments, &)
        raise ArgumentError, "ManySegmentAnt needs at least 1 segment, got #{segments}" if segments < 1

        body = (1...segments).map { |index| ant_segment(index) }.join
        joints = (0...segments).flat_map { |i| ["hip1_#{i}", "ankle1_#{i}", "hip2_#{i}", "ankle2_#{i}"] }
        load('many_segment_ant', body + ('</body>' * (segments - 1)), joints, &)
      end

      def load(name, body, joints)
        actuators = joints.map do |joint|
          %(<motor ctrllimited="true" ctrlrange="-1 1" gear="150" joint="#{joint}"/>)
        end
        values = { 'body' => body, 'actuators' => actuators.join("\n") }
        xml = File.read(RbMuJoCoGymAI.asset('mamujoco', "#{name}.xml.template"), encoding: 'UTF-8')
        Tempfile.create([name, '.xml']) do |file|
          file.write(xml.gsub(/\{\{ (\w+) \}\}/) { values.fetch(Regexp.last_match(1)) })
          file.close
          yield file.path
        end
      end

      # Osie kolejnych stawów mają przeciwne zwroty, oprócz ostatniego.
      def swimmer_segment(index, last:)
        <<~XML
          <body name="#{last ? 'back' : "mid#{index}"}" pos="-1 0 0">
            <geom density="1000" fromto="0 0 0 -1 0 0" size="0.1" type="capsule"/>
            <joint axis="0 0 #{last || index.odd? ? 1 : -1}" limited="true" name="rot#{index}" pos="0 0 0"
                   range="-100 100" type="hinge"/>
        XML
      end

      def ant_segment(index)
        legs = SIDES.map { |side| ant_leg(index, side) }
        <<~XML
          <body name="torso_#{index}" pos="-1 0 0">
            <geom density="100" fromto="1 0 0 0 0 0" size="0.1" type="capsule"/>
            #{legs.join}
        XML
      end

      def ant_leg(index, names)
        leg, thigh, hip, ankle, side = names
        <<~XML
          <body name="#{leg}_#{index}" pos="0 0 0">
            <geom fromto="0 0 0 0 #{0.2 * side} 0" size="0.08" type="capsule"/>
            <body name="#{thigh}_#{index}" pos="0 #{0.2 * side} 0">
              <joint axis="0 0 1" name="#{hip}_#{index}" pos="0 0 0" range="-30 30" type="hinge"/>
              <geom fromto="0 0 0 -0.2 #{0.2 * side} 0" size="0.08" type="capsule"/>
              <body pos="-0.2 #{0.2 * side} 0">
                <joint axis="#{side} 1 0" name="#{ankle}_#{index}" pos="0 0 0" range="-70 -30" type="hinge"/>
                <geom fromto="0 0 0 -0.4 #{0.4 * side} 0" size="0.08" type="capsule"/>
              </body>
            </body>
          </body>
        XML
      end

      private_class_method :load, :swimmer_segment, :ant_segment, :ant_leg
    end
  end
end
