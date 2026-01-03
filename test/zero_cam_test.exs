defmodule ZeroCamTest do
  use ExUnit.Case
  doctest ZeroCam

  test "greets the world" do
    assert ZeroCam.hello() == :world
  end
end
