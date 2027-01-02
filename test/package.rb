# `spin test`, which `spin publish` asks for: every test of this package. They
# need CyberTrain, which the package does not depend on, so this program runs
# the scripts that bring a checkout of it, ../CyberTrain or CYBERTRAIN_ROOT:
# script/generator-test, under Ruby, and script/test, which compiles
# test/framework/*.rb. It shows their output only when they fail.
failed = false
["script/generator-test", "script/test"].each do |script|
  out = `#{script} 2>&1`
  if $?.success?
    puts "ok   #{script}"
  else
    puts out
    puts "FAIL #{script}"
    failed = true
  end
end
exit 1 if failed
