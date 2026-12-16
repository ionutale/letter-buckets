<script lang="ts">
	import { m } from '#lib/paraglide/messages.js';
	import { localizeHref } from '#lib/paraglide/runtime.js';
</script>

<svelte:head>
	<title>{m.privacy_title()} — {m.app_name()}</title>
</svelte:head>

<main class="privacy lb-safe">
	<header class="top">
		<a class="round" href={localizeHref('/')} aria-label={m.back()}>←</a>
		<div>
			<h1>{m.privacy_title()}</h1>
			<p>{m.privacy_updated()}</p>
		</div>
	</header>

	<section>
		<p>{m.privacy_intro()}</p>
	</section>

	<section>
		<h2>{m.privacy_app_heading()}</h2>
		<ul>
			<li>{m.privacy_app_data()}</li>
			<li>{m.privacy_app_offline()}</li>
			<li>{m.privacy_app_downloads()}</li>
			<li>{m.privacy_app_storage()}</li>
			<li>{m.privacy_app_gamecenter()}</li>
		</ul>
	</section>

	<section>
		<h2>{m.privacy_web_heading()}</h2>
		<p>{m.privacy_web_text()}</p>
	</section>

	<section class="contact">
		<p>
			{m.privacy_contact()}
			<a href="https://aiu-media.com/en/#contact">aiu-media.com/en/#contact</a>
		</p>
	</section>
</main>

<style>
	.privacy {
		display: grid;
		align-content: start;
		gap: var(--lb-space-5);
		width: 100%;
		max-width: 760px;
		margin: 0 auto;
	}
	.top {
		display: flex;
		align-items: center;
		gap: var(--lb-space-3);
	}
	.round {
		display: grid;
		place-items: center;
		width: 48px;
		height: 48px;
		border-radius: 50%;
		background: var(--lb-paper-2);
		color: var(--lb-ink);
		font-size: 1.4rem;
		text-decoration: none;
		flex: 0 0 auto;
	}
	h1 {
		font-size: var(--lb-text-xl);
		margin: 0;
	}
	h2 {
		font-size: var(--lb-text-md);
		color: var(--lb-ink-soft);
		margin: 0 0 var(--lb-space-2);
	}
	.top p {
		margin: 0;
		color: var(--lb-ink-soft);
		font-weight: 700;
	}
	section {
		background: var(--lb-paper-2);
		border: 2px solid var(--lb-border);
		border-radius: var(--lb-radius);
		padding: var(--lb-space-5);
	}
	section p {
		margin: 0;
		line-height: 1.6;
	}
	ul {
		margin: 0;
		padding-left: var(--lb-space-5);
		display: grid;
		gap: var(--lb-space-2);
		line-height: 1.6;
	}
	.contact {
		background: transparent;
		border: 0;
		padding: var(--lb-space-3) 0 0;
		color: var(--lb-ink-soft);
	}
	.contact a {
		color: var(--lb-ochre-dark);
		font-weight: 800;
	}
</style>
