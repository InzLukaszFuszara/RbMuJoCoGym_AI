Feature: Basic tutorials
  The reader copies code from the site, runs it with the installed gem and gets the same results.

  Scenario Outline: <tutorial>
    Given I open the tutorial site in English
    When I choose the tutorial "<tutorial>" from the list
    And I add the code of each step to a file and run it, getting the output shown on the page every time
    And I add the solution of the exercise
    Then the program finally prints "<result>"

    Examples:
      | tutorial                      | result                                                                                       |
      | Your first environment        | 33                                                                                           |
      | Action and observation spaces | [17] [348]                                                                                   |
      | The episode loop              | true                                                                                         |
      | Seeds and repeatability       | 10                                                                                           |
      | Your first controller         | true                                                                                         |
      | The observation as a tensor   | [3] true                                                                                     |
      | A tour of the robots          | PointMaze_LargeDense-v3 PointMaze_Large_Diverse_GDense-v3 PointMaze_Large_Diverse_GRDense-v3 |
      | See the robot                 | [200, 200, 3]                                                                                |
      | Set up the camera             | pendulum_3.png: [360, 480, 3] pendulum_6.png: [360, 480, 3] false                            |
      | Sparse and dense rewards      | true                                                                                         |
      | A ball in a maze              | 10 / 10                                                                                      |
      | Your own maze                 | Unknown maze cells: x                                                                        |
      | Balance a pendulum            | true                                                                                         |
      | Make the cheetah run          | true                                                                                         |
      | Push a block                  | 1 / 20                                                                                       |
      | The Shadow Hand               | [61, 153] 92                                                                                 |
      | Save and restore the state    | true                                                                                         |
      | A robot in the kitchen        | 1.0 true                                                                                     |
      | Compare policies              | 20 / 20                                                                                      |
      | Show motion in one picture    | [480, 400, 3]                                                                                |
