{:ok, module, binary} =
  :compile.file(~c"../test/apowers_test_transport.erl", [:binary])

{:module, ^module} = :code.load_binary(module, ~c"apowers_test_transport.erl", binary)

ExUnit.start()
