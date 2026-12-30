`include "tests/t001_reset.svh"
`include "tests/t002_registers.svh"
`include "tests/t003_tx_rates.svh"
`include "tests/t004_tx_full.svh"
`include "tests/t005_tx_disable.svh"
`include "tests/t006_rx_bytes.svh"
`include "tests/t007_rx_tolerance.svh"
`include "tests/t008_rx_overrun.svh"
`include "tests/t009_framing_break.svh"
`include "tests/t010_glitch.svh"
`include "tests/t011_timeout.svh"
`include "tests/t012_thresholds.svh"
`include "tests/t013_bus_error.svh"
`include "tests/t014_injection.svh"
`include "tests/t015_loopback.svh"
`include "tests/t016_clear_disable.svh"
`include "tests/t017_async_pin.svh"
`include "tests/t018_random.svh"
`include "tests/wf_scenarios.svh"
task run_test(input integer n);
  case (n)
    1: t001; 2: t002; 3: t003; 4: t004; 5: t005; 6: t006; 7: t007; 8: t008; 9: t009; 10: t010; 11: t011; 12: t012; 13: t013; 14: t014; 15: t015;
    16: t016; 17: t017; 18: t018;
    default: if (n > 100 && n < 118) wf(n - 100); else die("unknown test");
  endcase
endtask
