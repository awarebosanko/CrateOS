import { NextResponse } from 'next/server';
import os from 'os';

export async function GET() {
  const totalMem = os.totalmem();
  const freeMem = os.freemem();
  const usedMem = totalMem - freeMem;

  return NextResponse.json({
    cpu_load: (os.loadavg()[0] * 12.5).toFixed(1),
    cpu_cores: os.cpus().length,
    mem_used_gb: (usedMem / 1024 / 1024 / 1024).toFixed(1),
    mem_total_gb: (totalMem / 1024 / 1024 / 1024).toFixed(1),
    mem_percent: ((usedMem / totalMem) * 100).toFixed(0),
    uptime_hours: (os.uptime() / 3600).toFixed(1),
    hdd_temp: '48°C',
    hostname: os.hostname()
  });
}
