"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { spark, Listing } from "@/lib/spark";
import Script from "next/script";
import "./landing.css";

// The house landing, after joshuatree.jaybulb.com and jaybulb.com: a pill nav, one painted hero card, the live board,
// real screenshots in tiles, a closing card. Shots and art are in public/landing.

const MAC = "https://apps.apple.com/app/id6829546358";

const Paw = () => (
  <svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><circle cx="6" cy="9" r="2.2" /><circle cx="10" cy="5.5" r="2.2" /><circle cx="14" cy="5.5" r="2.2" /><circle cx="18" cy="9" r="2.2" /><path d="M12 11c-3 0-6 4-6 6.5 0 1.6 1.3 2.5 3 2.5 1.2 0 2-.6 3-.6s1.8.6 3 .6c1.7 0 3-.9 3-2.5C18 15 15 11 12 11z" /></svg>
);

// One card per pet (two neighbours can post the same cat), the ones with a photo first.
function stillOut(rows: Listing[]) {
  const seen = new Set<string>();
  return rows
    .filter((l) => {
      const key = `${l.pet_name || l.id} ${l.species}`.toLowerCase();
      return l.status === "active" && !seen.has(key) && seen.add(key);
    })
    .sort((a, b) => Number(!!b.photo_url) - Number(!!a.photo_url));
}

export default function Landing() {
  const [pets, setPets] = useState<Listing[]>([]);

  useEffect(() => {
    spark.from("listings").select("*").order("created_at", { ascending: false }).limit(100)
      .then(({ data }) => setPets(stillOut((data as Listing[]) ?? [])));
  }, []);

  return (
    <div className="lp" id="top">
      {/* eslint-disable-next-line @next/next/no-css-tags */}
      <link rel="stylesheet" href="/jf.css" />
      <Script src="/jf.js" strategy="afterInteractive" />
      <nav className="jn" aria-label="Sighting">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <a className="jn-brand" href="#top"><img src="/icon.svg" alt="" width={18} height={18} />Sighting</a>
        <Link className="jn-mid" href="/board">Board</Link>
        <a className="jn-mid" href="#how">How it works</a>
        <a className="jn-mid" href="#specs">Specs</a>
        <a className="jn-mid" href={MAC}>Mac app</a>
        <span className="jn-end"><Link className="jn-cta" href="/post">Post a pet</Link><time /></span>
      </nav>

      <main>
        <section className="hero-card">
          <picture>
            <source media="(max-width: 640px)" srcSet="/landing/meadow-phone.webp" />
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img className="art" src="/landing/meadow.webp" alt="A painting of a tabby cat half hidden in a flowering meadow" width={1800} height={1144} fetchPriority="high" />
          </picture>
          <h1>Bring them <em>home.</em></h1>
          <p className="lead">A public board for lost and found pets. Post in a minute, no account.</p>
          <div className="cta">
            <Link className="btn white" href="/post">Post a lost or found pet</Link>
            <Link className="btn clear" href="/board">Browse the board</Link>
          </div>
          <p className="credit">Spot the cat. Bruno Liljefors, 1919.</p>
        </section>

        {pets.length > 0 && (
          <section className="sec wrap">
            <div className="head">
              <h2>Still out there.</h2>
              <p>Real posts, on the board right now.</p>
            </div>
            <ul className="pets">
              {pets.slice(0, 4).map((l) => (
                <li key={l.id}>
                  <Link href={`/listing?id=${l.id}`}>
                    <div className="pic">
                      <Paw />
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      {l.photo_url && <img src={l.photo_url} alt="" loading="lazy" onError={(e) => e.currentTarget.remove()} />}
                    </div>
                    <b>{l.pet_name || `${l.color ?? ""} ${l.species}`.trim().replace(/^./, (c) => c.toUpperCase())}</b>
                    <span>{l.type === "found" ? "Found" : "Last seen"}: {l.last_seen_location}</span>
                  </Link>
                </li>
              ))}
            </ul>
            <p className="more"><Link className="btn soft" href="/board">See the whole board</Link></p>
          </section>
        )}

        <section className="sec wrap" id="how">
          <div className="head">
            <h2>Made for the first hour.</h2>
            <p>A stack of posters takes an afternoon. This takes a minute.</p>
          </div>
          <div className="tiles">
            <article className="tile w4">
              <h3>A board, not a feed.</h3>
              <p>Split lost from found. Search by name, species, colour or street. Nothing scrolls away.</p>
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <div className="shot"><img src="/landing/board.webp" alt="The Sighting board: cards for lost pets, with search and filters" width={1280} height={720} loading="lazy" /></div>
            </article>
            <article className="tile">
              <h3>Posted in a minute.</h3>
              <p>A photo, a place and a number to call. No account.</p>
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <div className="phone"><img src="/landing/post.webp" alt="Posting a pet on a phone" width={640} height={1000} loading="lazy" /></div>
            </article>
            <article className="tile">
              <h3>Print it for the pole.</h3>
              <p>Every post is also a poster, with a link back to the page.</p>
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <div className="phone paper"><img src="/landing/poster.webp" alt="A printed lost cat poster" width={640} height={760} loading="lazy" /></div>
            </article>
            <article className="tile w4">
              <h3>See where.</h3>
              <p>Open the map and every pin is a post, so someone two streets over sees it first.</p>
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <div className="shot"><img src="/landing/map.webp" alt="The board as a map, with a pin for each pet" width={1280} height={720} loading="lazy" /></div>
            </article>
            <article className="tile w6">
              <h3>Hear about it first.</h3>
              <p>Give the board your street and city, and get an email when a pet is posted near you.</p>
              <p className="big"><Link href="/board">Turn on alerts</Link></p>
            </article>
            <article className="tile">
              <h3>Only you can close it.</h3>
              <p>Posting gives you a private link. Use it to mark them home.</p>
            </article>
            <article className="tile">
              <h3>Happy endings, kept.</h3>
              <p>Mark a pet home and it moves to the Reunited tab, so the good news stays on the board.</p>
            </article>
            <article className="tile acc">
              <h3>On your Mac, too.</h3>
              <p>A native app, free on the Mac App Store.</p>
              <p className="big"><a href={MAC}>Get it</a></p>
            </article>
          </div>
        </section>
        <section className="jf-specs" id="specs"><h2>Tech specs</h2><dl><div><dt>Runs on</dt><dd>The web and the Mac</dd></div><div><dt>Posts</dt><dd>Lost or found, with a photo, a place and a number</dd></div><div><dt>Finds</dt><dd>Search by name, species, colour or street, or on the map</dd></div><div><dt>Alerts</dt><dd>An email when a pet is posted near you</dd></div><div><dt>Account</dt><dd>Optional. A private link closes your post</dd></div><div><dt>Price</dt><dd>Free, no ads</dd></div><div><dt>Source</dt><dd><a href="https://github.com/nulljosh/sighting">Open on GitHub</a>, MIT</dd></div></dl></section>
      </main>

      {/* eslint-disable-next-line @next/next/no-img-element, @next/next/no-html-link-for-pages */}
      <footer className="jf">
  <div className="jf-top"><img src="/icon.svg" alt="" width={72} height={72} /><div><h2>Seen someone’s cat?</h2><p>Take a photo, say where you are, and post it. Their person is looking.</p></div></div>
  <nav className="jf-dir" aria-label="Footer"><div><h3>Use it</h3><ul><li><a href="/post">Post a pet</a></li><li><a href="/board">Open the board</a></li><li><a href="https://apps.apple.com/app/id6829546358">Mac app</a></li></ul></div><div><h3>Project</h3><ul><li><a href="https://github.com/nulljosh/sighting">Source</a></li><li><a href="/privacy.html">Privacy</a></li><li><a href="#how">How it works</a></li></ul></div><div><h3>More</h3><ul><li><a href="https://jaybulb.com">More apps</a></li><li><a href="mailto:info@jaybulb.com?subject=Sighting">Feedback</a></li><li><a href="#top">Back to top</a></li></ul></div></nav>
  <div className="jf-bar"><p>Sighting &middot; MIT &middot; &copy; 2026 Joshua Trommel &middot; Made with <span className="jf-heart">&hearts;</span> in Langley, BC</p></div>
  <div className="jf-scene" data-mark="/mark.svg" aria-hidden="true"><canvas></canvas></div>
</footer>
    </div>
  );
}
