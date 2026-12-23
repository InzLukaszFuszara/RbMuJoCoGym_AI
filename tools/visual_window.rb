# frozen_string_literal: true

# Test wizualny okna: wykonuje kroki myszą i klawiaturą, a po każdym zapisuje sekwencję zrzutów ekranu.
# Zasady opisu zrzutów są w VISUAL.md.
#
#   xvfb-run -a -s '-screen 0 800x700x24' bundle exec ruby -Ilib tools/visual_window.rb KATALOG ŚRODOWISKO CZĘŚĆ
#
# CZĘŚĆ to mysz, klawiatura albo animacja, np. tmp/visual/mysz FetchPush-v4 mysz.
#
# Potrzebuje programów xdotool i import (ImageMagick), biblioteki GLFW oraz ekranu.

require 'fileutils'
require 'rbmujocogym_ai'

# Prowadzi okno środowiska i zapisuje zrzuty.
class WindowSession
  # Liczba klatek rysowanych przed kolejnymi zrzutami jednej sekwencji.
  SEQUENCE = [1, 3, 6].freeze
  TITLE = 'RbMuJoCoGym_AI'

  def initialize(directory, id)
    @directory = directory
    FileUtils.mkdir_p(directory)
    @env = RbMuJoCoGymAI.make(id, render_mode: 'human', width: 480, height: 480)
    @log = File.open(File.join(directory, 'log.txt'), 'a')
    @number = 0
  end

  attr_reader :env

  # Wykonuje krok, a potem zapisuje sekwencję zrzutów i ustawienia kamery.
  def step(name)
    yield
    @number += 1
    paths = SEQUENCE.each_with_index.map do |frames, index|
      draw(frames)
      shot(format('%<number>02d_%<name>s_%<shot>d.png', number: @number, name: name, shot: index + 1))
    end
    strip(paths, format('%<number>02d_%<name>s.png', number: @number, name: name))
    record(name)
  end

  # Animacja: środowisko działa bez przerwy, a zrzut powstaje co sekundę, od chwili 0 do końca.
  def animation(name, seconds: 5)
    frames = 0
    start = clock
    paths = (0..seconds).map do |second|
      while clock < start + second
        yield frames
        frames += 1
      end
      shot(format('%<name>s_%<second>ds.png', name: name, second: second))
    end
    strip(paths, "#{name}.png")
    log("#{name}: #{frames} frames in #{seconds} s, simulation time #{env.simulation.data.time.round(2)}")
  end

  def draw(frames = 1) = frames.times { env.render }

  # Polecenie dla xdotool, po którym okno odbiera zdarzenia.
  def input(*arguments)
    run('xdotool', *arguments.map(&:to_s))
    draw(2)
  end

  # Każdy ruch myszy i każde naciśnięcie to osobny krok z własną sekwencją zrzutów.
  def pointer(name, x, y) = step(name) { input('mousemove', '--window', window, x, y) }

  # Naciska przycisk na środku okna, przesuwa mysz w kilku ruchach i puszcza przycisk.
  def drag(name, button, horizontal, vertical, moves: 8)
    pointer("#{name}_srodek", 240, 240)
    step("#{name}_nacisniety") { input('mousedown', button) }
    step("#{name}_przesuniety") do
      moves.times { input('mousemove_relative', '--', horizontal / moves, vertical / moves) }
    end
    step("#{name}_puszczony") { input('mouseup', button) }
  end

  def wheel(name, button, count = 1) = step(name) { count.times { input('click', button) } }

  def key(name, key)
    step("#{name}_nacisniety") { input('keydown', key) }
    step("#{name}_puszczony") { input('keyup', key) }
  end

  def window = @window ||= IO.popen(['xdotool', 'search', '--name', TITLE], &:read).lines.first.strip

  def close
    env.close
    @log.close
  end

  private

  def run(*command) = system(*command) || raise("Command failed: #{command.join(' ')}")

  def clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)

  # Zrzut całego ekranu.
  def shot(name) = File.join(@directory, name).tap { |path| run('import', '-window', 'root', path) }

  # Zrzuty jednej sekwencji obok siebie.
  def strip(paths, name) = run('convert', *paths, '+append', File.join(@directory, name))

  def log(line)
    @log.puts(line)
    puts line
  end

  def record(name)
    window = env.unwrapped.instance_variable_get(:@renderer).instance_variable_get(:@window)
    state = window.closed? ? 'window closed' : camera(window.view.camera)
    log("#{@number} #{name}: #{state}")
  end

  def camera(camera)
    lookat = camera.lookat.to_a.map { |value| value.round(3) }
    "camera #{camera.fixedcamid} azimuth #{camera.azimuth.round(1)} elevation #{camera.elevation.round(1)} " \
      "distance #{camera.distance.round(3)} lookat #{lookat} time #{env.simulation.data.time.round(3)}"
  end
end

directory = ARGV.fetch(0, 'tmp/visual')
id = ARGV.fetch(1, 'FetchPush-v4')
case ARGV.fetch(2, 'mysz')
when 'mysz'
  session = WindowSession.new(directory, id)
  session.step('start') { session.env.reset(seed: 0) }
  session.pointer('mysz_bez_przycisku', 380, 300)
  session.drag('lewy_w_prawo', 1, 120, 0)
  session.drag('lewy_w_dol', 1, 0, 80)
  session.drag('prawy_w_prawo', 3, 80, 0)
  session.drag('prawy_w_gore', 3, 0, -80)
  session.wheel('kolko_w_gore', 4)
  session.wheel('kolko_w_gore_5_razy', 4, 5)
  session.wheel('kolko_w_dol', 5)
  session.wheel('kolko_w_dol_8_razy', 5, 8)
  # Przycisk zamykania na pasku tytułu, 14 pikseli od prawej krawędzi okna.
  session.step('zamkniecie_myszka') { session.input('mousemove', '--window', session.window, 470, -10, 'click', 1) }
when 'klawiatura'
  session = WindowSession.new(directory, id)
  session.step('start') { session.env.reset(seed: 0) }
  session.input('windowfocus', session.window)
  4.times { |index| session.key("tab_#{index + 1}", 'Tab') }
  session.drag('kamera_modelu', 1, 80, 40)
  session.step('kroki_srodowiska') { 20.times { session.env.step([1.0, 0.0, 0.5, 1.0]) } }
  session.key('nieznany_klawisz', 'q')
  session.key('tab_powrot', 'Tab')
  session.step('zmiana_rozmiaru') { session.input('windowsize', session.window, 600, 360) }
  session.step('esc') { session.input('key', 'Escape') }
  session.step('kroki_po_zamknieciu') { 3.times { session.env.step([0.0, 0.0, 0.0, 0.0]) } }
when 'animacja'
  session = WindowSession.new(directory, id)
  session.env.reset(seed: 0)
  size = session.env.action_space.low.size
  session.animation(id) do |frame|
    action = Array.new(size) { |index| Math.sin((0.15 * frame) + index) }
    _observation, _reward, terminated, truncated, = session.env.step(action)
    session.env.reset if terminated || truncated
  end
else abort 'Podaj część: mysz, klawiatura albo animacja'
end
session.close
