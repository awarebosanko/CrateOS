"use client";
import { useEffect, useState } from 'react';

export default function CrateOS() {
  const [sys, setSys] = useState<any>(null);
  const [qbit, setQbit] = useState<any>(null);

  useEffect(() => {
    const fetchData = async () => {
      const [sysRes, qbitRes] = await Promise.all([
        fetch('/api/sys'),
        fetch('/api/qbit')
      ]);
      setSys(await sysRes.json());
      setQbit(await qbitRes.json());
    };
    fetchData();
    const interval = setInterval(fetchData, 3000);
    return () => clearInterval(interval);
  }, []);

  if (!sys || !qbit) return <div className="min-h-screen bg-black text-green-500 flex items-center justify-center font-mono">INITIALIZING CRATEOS...</div>;

  return (
    <main className="min-h-screen bg-black text-green-400 p-6 font-mono text-sm">
      <header className="border-b border-green-800 pb-3 mb-6 flex justify-between">
        <div>
          <h1 className="text-3xl font-bold tracking-tight">CRATE<span className="text-cyan-400">OS</span> <span className="text-xs text-green-700">v2.0-SPRING</span></h1>
          <p className="text-xs text-green-700 mt-1">SYSTEM_STATUS: ONLINE // {sys.hostname.toUpperCase()}</p>
        </div>
        <div className="text-right text-xs text-green-700">
          <p>UPTIME: {sys.uptime_hours}h</p>
          <p>HDD_TEMP: {sys.hdd_temp}</p>
        </div>
      </header>

      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        
        <div className="border border-green-800 bg-gray-900/30 p-4 rounded">
          <h2 className="text-xs font-bold border-b border-green-800 pb-2 mb-3">/dev/system</h2>
          <div className="space-y-3 text-xs">
            <div>
              <div className="flex justify-between mb-1">
                <span>CPU_LOAD</span>
                <span>{sys.cpu_load}%</span>
              </div>
              <div className="w-full bg-gray-800 h-1.5 rounded overflow-hidden">
                <div className="bg-green-500 h-1.5" style={{width: `${sys.cpu_load}%`}}></div>
              </div>
            </div>
            <div>
              <div className="flex justify-between mb-1">
                <span>MEM_USAGE</span>
                <span>{sys.mem_used_gb}G / {sys.mem_total_gb}G</span>
              </div>
              <div className="w-full bg-gray-800 h-1.5 rounded overflow-hidden">
                <div className="bg-purple-500 h-1.5" style={{width: `${sys.mem_percent}%`}}></div>
              </div>
            </div>
          </div>
        </div>

        <div className="border border-cyan-800 bg-gray-900/30 p-4 rounded">
          <h2 className="text-xs font-bold border-b border-cyan-800 pb-2 mb-3 text-cyan-400">/net/torrents</h2>
          <div className="text-xs space-y-2">
            <div className="flex justify-between text-cyan-400 mb-3">
              <span>↓ {qbit.download_speed_mbps} MB/s</span>
              <span>↑ {qbit.upload_speed_mbps} MB/s</span>
            </div>
            <div className="text-gray-400 mb-1">ACTIVE: {qbit.active_torrents}/{qbit.total_torrents}</div>
            {qbit.torrents?.map((t: any, i: number) => (
              <div key={i} className="border border-cyan-900 bg-black p-2">
                <p className="truncate text-[10px]">{t.name}</p>
                <div className="w-full bg-gray-800 h-1 mt-1">
                  <div className="bg-cyan-400 h-1" style={{width: `${t.progress}%`}}></div>
                </div>
                <p className="text-right text-[9px] text-cyan-700 mt-0.5">{t.progress}% - {t.eta}</p>
              </div>
            ))}
          </div>
        </div>

        <div className="border border-pink-800 bg-gray-900/30 p-4 rounded">
          <h2 className="text-xs font-bold border-b border-pink-800 pb-2 mb-3 text-pink-400">/docker/status</h2>
          <div className="text-xs text-pink-400 space-y-1">
            <div className="flex justify-between"><span>jellyfin</span><span className="text-green-500">●</span></div>
            <div className="flex justify-between"><span>sonarr</span><span className="text-green-500">●</span></div>
            <div className="flex justify-between"><span>radarr</span><span className="text-green-500">●</span></div>
            <div className="flex justify-between"><span>navidrome</span><span className="text-green-500">●</span></div>
          </div>
        </div>

      </div>
    </main>
  );
}