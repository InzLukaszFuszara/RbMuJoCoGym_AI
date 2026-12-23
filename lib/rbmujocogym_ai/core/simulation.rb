# frozen_string_literal: true

require 'tempfile'

module RbMuJoCoGymAI
  # Model i stan MuJoCo z dostępem do elementów po nazwie. Położenia i prędkości są tablicami Float.
  # Pola qpos, qvel, ctrl i podobne to widoki DoubleView na pamięć C.
  class Simulation
    OBJECTS = { body: [MuJoCo::MJOBJ_BODY, :nbody], joint: [MuJoCo::MJOBJ_JOINT, :njnt],
                geom: [MuJoCo::MJOBJ_GEOM, :ngeom], site: [MuJoCo::MJOBJ_SITE, :nsite],
                camera: [MuJoCo::MJOBJ_CAMERA, :ncam], actuator: [MuJoCo::MJOBJ_ACTUATOR, :nu],
                sensor: [MuJoCo::MJOBJ_SENSOR, :nsensor] }.freeze
    QPOS_SIZES = { MuJoCo::MJJNT_FREE => 7, MuJoCo::MJJNT_BALL => 4 }.freeze
    QVEL_SIZES = { MuJoCo::MJJNT_FREE => 6, MuJoCo::MJJNT_BALL => 3 }.freeze
    private_constant :OBJECTS, :QPOS_SIZES, :QVEL_SIZES

    # Obiekt z metodą call(symulacja, liczba kroków), który zastępuje zwykłe kroki, albo nil.
    attr_accessor :stepper
    attr_reader :model, :data, :qpos, :qvel, :ctrl, :xpos, :xquat, :site_xpos, :site_xmat, :sensordata, :cfrc_ext

    # source: ścieżka pliku MJCF albo URDF lub tekst XML, który zaczyna się od znaku <.
    def initialize(source)
      @model = source.lstrip.start_with?('<') ? parse(source) : load(source)
      @data = MuJoCo.mj_make_data(model)
      @memory = [model, data]
      ObjectSpace.define_finalizer(self, self.class.release(@memory))
      cache_views
      @ids = {}
      @views = {}
    end

    # Zwalnia pamięć C dokładnie raz: z close albo przy usuwaniu obiektu.
    def self.release(memory)
      proc do
        model, data = memory.shift(2)
        MuJoCo.mj_delete_data(data) if data
        MuJoCo.mj_delete_model(model) if model
      end
    end

    # Zwalnia pamięć MuJoCo. Kolejne wywołania nic nie robią.
    def close = self.class.release(@memory).call
    def closed? = @memory.empty?

    # Wykonuje kroki symulacji. Z ustawionym stepper robi to on, np. dla wielu symulacji naraz (VectorEnv).
    def step(count = 1)
      return stepper.call(self, count) if stepper

      count.times { Engine.step(@model_pointer, @data_pointer) }
    end

    # Przelicza położenia, czujniki i siły bez ruchu czasu (`mj_forward`).
    def forward = Engine.forward(@model_pointer, @data_pointer)

    # Siły zewnętrzne (cfrc_ext) i przyspieszenia ciał, które MuJoCo liczy tylko na żądanie.
    def rne_post_constraint = Engine.rne_post_constraint(@model_pointer, @data_pointer)

    # Stan początkowy modelu, razem ze sterowaniem i pamięcią solvera.
    def reset_data = MuJoCo.mj_reset_data(model, data)

    # Krok czasu modelu w sekundach.
    def timestep = model.opt.timestep

    # Ustawia położenia i prędkości, a potem przelicza wielkości zależne.
    def set_state(positions, velocities)
      { qpos => positions, qvel => velocities }.each do |view, values|
        raise ArgumentError, "Expected #{view.size} values, got #{values.size}" unless view.size == values.size

        view.replace(values)
      end
      forward
    end

    # Numer elementu o podanej nazwie, np. id(:site, 'robot0:grip').
    def id(type, name)
      @ids[[type, name]] ||= MuJoCo.mj_name2id(model, OBJECTS.fetch(type).first, name).tap do |number|
        raise ArgumentError, "The model has no #{type} named #{name}" if number.negative?
      end
    end

    # Nazwy elementów w kolejności numerów. Elementy bez nazwy są pominięte.
    def names(type)
      object, count = OBJECTS.fetch(type)
      Array.new(model.public_send(count)) { |index| MuJoCo.mj_id2name(model, object, index) }.compact.reject(&:empty?)
    end

    # Wiersz macierzy z modelu lub stanu jako tablica.
    def row(view, index) = view.row_values(index)

    # Położenie bryły w układzie świata.
    def body_xpos(name) = row(xpos, id(:body, name))

    # Położenie znacznika (site) w układzie świata.
    def site_position(name) = row(site_xpos, id(:site, name))

    # Macierz obrotu znacznika: trzy wiersze po trzy liczby.
    def site_rotation(name) = row(site_xmat, id(:site, name)).each_slice(3).to_a

    # Prędkości punktu: liniowa i kątowa.
    def site_velocity(name)
      count = model.nv
      linear, angular = @jacobians ||= Array.new(2) { FFI::MemoryPointer.new(:double, 3 * count) }
      Engine.jac_site(@model_pointer, @data_pointer, linear, angular, id(:site, name))
      velocities = qvel.to_a
      [linear, angular].map do |jacobian|
        jacobian.read_array_of_double(3 * count).each_slice(count).map { |line| Vec.dot(line, velocities) }
      end
    end

    # Zakresy indeksów stawu w qpos i qvel.
    def qpos_range(name) = joint_range(name, :jnt_qposadr, QPOS_SIZES)

    # Zakres indeksów prędkości stawu w `qvel`.
    def qvel_range(name) = joint_range(name, :jnt_dofadr, QVEL_SIZES)

    # Położenie stawu: jedna liczba, 7 dla stawu swobodnego albo 4 dla kulowego.
    def joint_qpos(name) = read(qpos, qpos_range(name))

    # Prędkość stawu: jedna liczba, 6 dla stawu swobodnego albo 3 dla kulowego.
    def joint_qvel(name) = read(qvel, qvel_range(name))

    # Ustawia położenie stawu.
    def set_joint_qpos(name, values) = write(qpos, qpos_range(name), values)

    # Ustawia prędkość stawu.
    def set_joint_qvel(name, values) = write(qvel, qvel_range(name), values)

    # Dowolne pole mjData jako tablica Float, np. values(:cvel).
    def values(field)
      return tendon_jacobian if field == :ten_J

      (@views[field] ||= data.public_send(field)).to_a
    end

    # Położenia i prędkości wszystkich stawów, których nazwa zaczyna się od "robot".
    def robot_state
      @robot_indices ||= begin
        joints = names(:joint).select { |name| name.start_with?('robot') }
        [joints.flat_map { |name| qpos_range(name).to_a }, joints.flat_map { |name| qvel_range(name).to_a }]
      end
      [qpos.to_a.values_at(*@robot_indices[0]), qvel.to_a.values_at(*@robot_indices[1])]
    end

    # Położenie i obrót ciała mocap.
    def set_mocap(name, position, rotation)
      index = model.body_mocapid[id(:body, name)]
      data.mocap_pos.row(index).replace(position)
      data.mocap_quat.row(index).replace(rotation)
    end

    # Pary [numer mocap, numer ciała] połączone więzami typu weld.
    def mocap_welds
      @mocap_welds ||= weld_ids.map do |index|
        first = model.eq_obj1id[index]
        second = model.eq_obj2id[index]
        mocap = model.body_mocapid[first]
        mocap == -1 ? [model.body_mocapid[second], first] : [mocap, second]
      end
    end

    # Usuwa przesunięcie zapisane w więzach, które ciągną robota za ciałem mocap.
    def reset_mocap_welds
      weld_ids.each do |index|
        weld = model.eq_data.row(index)
        3.times { |axis| weld[3 + axis] = weld[axis] }
        [1.0, 0.0, 0.0, 0.0].each_with_index { |value, offset| weld[6 + offset] = value }
      end
      forward
    end

    private

    def load(path)
      raise ModelError, "File #{path} does not exist" unless File.exist?(path)

      message = +''
      MuJoCo.mj_load_xml(path, nil, message, 1000) or raise ModelError, "#{path}: #{message}"
    end

    def parse(xml)
      Tempfile.create(['model', '.xml']) do |file|
        file.write(xml)
        file.close
        load(file.path)
      end
    end

    # Jakobian ścięgien [ntendon * nv]. MuJoCo przechowuje tylko jego niezerowe elementy.
    def tendon_jacobian
      columns = model.nv
      dense = Array.new(model.ntendon * columns, 0.0)
      model.ntendon.times do |tendon|
        start = model.ten_J_rowadr[tendon]
        (start...(start + model.ten_J_rownnz[tendon])).each do |index|
          dense[(tendon * columns) + model.ten_J_colind[index]] = data.ten_J[index]
        end
      end
      dense
    end

    def cache_views
      @model_pointer = model.to_ptr
      @data_pointer = data.to_ptr
      %i[qpos qvel ctrl xpos xquat site_xpos site_xmat sensordata cfrc_ext].each do |name|
        instance_variable_set(:"@#{name}", DoubleView.wrap(data.public_send(name)))
      end
    end

    def weld_ids
      return [] if model.nmocap.zero?

      @weld_ids ||= (0...model.neq).select { |index| model.eq_type[index] == MuJoCo::MJEQ_WELD }
    end

    def joint_range(name, address, sizes)
      (@ranges ||= {})[[address, name]] ||= begin
        joint = id(:joint, name)
        start = model.public_send(address)[joint]
        start...(start + sizes.fetch(model.jnt_type[joint], 1))
      end
    end

    def read(view, range) = view[range.begin, range.size]

    def write(view, range, values)
      values = Array(values)
      raise ArgumentError, "Expected #{range.size} values, got #{values.size}" unless values.size == range.size

      range.zip(values) { |index, value| view[index] = value }
    end
  end
end
